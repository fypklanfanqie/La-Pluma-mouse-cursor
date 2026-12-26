using System;
using System.IO;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
public static class CursorProbe {
    [StructLayout(LayoutKind.Sequential)]
    struct IconInfo { public int icon, x, y; public IntPtr mask, color; }
    [StructLayout(LayoutKind.Sequential)]
    struct BitmapInfo { public int type, width, height, stride; public ushort planes, bpp; public IntPtr bits; }
    [StructLayout(LayoutKind.Sequential)]
    struct CursorInfo { public int size, flags; public IntPtr handle; public int x,y; }
    [DllImport("user32.dll", SetLastError=true)] static extern bool GetCursorInfo(ref CursorInfo c);
    [DllImport("user32.dll", SetLastError=true)] static extern bool GetIconInfo(IntPtr h, out IconInfo i);
    [DllImport("gdi32.dll", SetLastError=true)] static extern int GetObjectW(IntPtr h,int bytes,out BitmapInfo b);
    [DllImport("gdi32.dll", SetLastError=true)] static extern int GetBitmapBits(IntPtr h,int bytes,byte[] bits);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr h);
    [DllImport("user32.dll", SetLastError=true,CharSet=CharSet.Unicode)] static extern IntPtr LoadImageW(IntPtr module,string path,int type,int w,int h,int flags);
    [DllImport("user32.dll")] static extern bool DestroyCursor(IntPtr h);
    [DllImport("user32.dll", SetLastError=true)] static extern IntPtr LoadCursorW(IntPtr module,IntPtr id);
    [DllImport("user32.dll")] public static extern uint GetDpiForSystem();
    [DllImport("user32.dll")] public static extern int GetSystemMetrics(int id);
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
    public sealed class Sample {
        public int Width, Height, X,Y;
        public string Pixels;
        public long Handle;
        public override string ToString() {return String.Format("{0}x{1}@{2},{3} {4}",Width,Height,X,Y,Pixels);}
    }
    static Sample Read(IntPtr h) {
        if(h==IntPtr.Zero) throw new Win32Exception();
        IconInfo info;
        if(!GetIconInfo(h,out info)) throw new Win32Exception();
        try {
            BitmapInfo b;
            bool mono=info.color==IntPtr.Zero;
            IntPtr bitmap=mono?info.mask:info.color;
            if(GetObjectW(bitmap,Marshal.SizeOf(typeof(BitmapInfo)),out b)==0) throw new Win32Exception();
            byte[] bits=new byte[checked(b.stride*b.height)];
            if(GetBitmapBits(bitmap,bits.Length,bits)!=bits.Length) throw new Win32Exception();
            using(var sha=SHA256.Create()) {
                return new Sample {Width=b.width,Height=mono?b.height/2:b.height,X=info.x,Y=info.y,
                    Handle=h.ToInt64(),Pixels=BitConverter.ToString(sha.ComputeHash(bits)).Replace("-","")};
            }
        } finally {
            if(info.color!=IntPtr.Zero) DeleteObject(info.color);
            if(info.mask!=IntPtr.Zero) DeleteObject(info.mask);
        }
    }
    public static Sample Active() {
        CursorInfo c=new CursorInfo(); c.size=Marshal.SizeOf(c);
        if(!GetCursorInfo(ref c)) throw new Win32Exception();
        if((c.flags&1)==0) throw new InvalidOperationException("Cursor hidden");
        return Read(c.handle);
    }
    public static Sample SystemRole(int id) {return Read(LoadCursorW(IntPtr.Zero,new IntPtr(id)));}
    public static Sample FileSample(string path,int size) {
        IntPtr h=LoadImageW(IntPtr.Zero,path,2,size,size,0x10);
        if(h==IntPtr.Zero) throw new Win32Exception();
        try {return Read(h);} finally {DestroyCursor(h);}
    }
    [DllImport("user32.dll", EntryPoint="SystemParametersInfoW", ExactSpelling=true, SetLastError=true)]
    static extern bool SystemParametersInfo(uint action,uint param,IntPtr data,uint flags);
    [DllImport("user32.dll", SetLastError=true)] static extern bool SetSystemCursor(IntPtr h,uint id);
    [DllImport("user32.dll", SetLastError=true)] static extern IntPtr CopyIcon(IntPtr h);
    static int Error() {int e=Marshal.GetLastWin32Error(); return e==0 ? -1 : e;}
    public static int Reload(uint flags) {
        return SystemParametersInfo(0x57,0,IntPtr.Zero,flags) ? 0 : Error();
    }
    // Snapshot only private copies. Never hand a shared system handle to SetSystemCursor.
    public sealed class Saved : IDisposable {
        IntPtr copy;
        public Sample Original;
        public Saved(int id) {
            IntPtr h=LoadCursorW(IntPtr.Zero,new IntPtr(id));
            Original=Read(h);
            copy=CopyIcon(h);
            if(copy==IntPtr.Zero) throw new Win32Exception();
        }
        public void Restore(int id) {
            if(SystemRole(id).ToString()==Original.ToString()) return;
            if(!SetSystemCursor(copy,(uint)id)) throw new Win32Exception();
            copy=IntPtr.Zero;
            if(SystemRole(id).ToString()!=Original.ToString()) throw new IOException("Rollback mismatch");
        }
        public void Dispose() {
            if(copy!=IntPtr.Zero) DestroyCursor(copy);
            copy=IntPtr.Zero;
        }
    }
    public static int ApplyFile(string path,int size,uint id) {
        IntPtr h=LoadImageW(IntPtr.Zero,path,2,size,size,0x10);
        if(h==IntPtr.Zero) return Error();
        if(SetSystemCursor(h,id)) return 0; // consumed by Windows
        int error=Error();
        DestroyCursor(h);
        return error;
    }
    // The shipped files contain a single 32-bit DIB. Check its real dimensions
    // before LoadImageW gets a chance to scale an incorrect input to fit.
    public static Sample VerifyFile(string path,int size,int x,int y) {
        byte[] b=File.ReadAllBytes(path);
        int edge=size==256 ? 0 : size;
        if(b.Length<62 || BitConverter.ToUInt16(b,0)!=0 || BitConverter.ToUInt16(b,2)!=2 ||
           BitConverter.ToUInt16(b,4)!=1 || b[6]!=edge || b[7]!=edge ||
           BitConverter.ToUInt16(b,10)!=x || BitConverter.ToUInt16(b,12)!=y ||
           x<0 || y<0 || x>=size || y>=size || BitConverter.ToInt32(b,14)!=b.Length-22 ||
           BitConverter.ToInt32(b,18)!=22 || BitConverter.ToInt32(b,22)!=40 ||
           BitConverter.ToInt32(b,26)!=size || BitConverter.ToInt32(b,30)!=size*2 ||
           BitConverter.ToUInt16(b,36)!=32 || b.Length<62+size*size*4)
            throw new InvalidDataException("Invalid CUR dimensions or hotspot: "+path);
        Sample s=FileSample(path,size);
        if(s.Width!=size || s.Height!=size || s.X!=x || s.Y!=y)
            throw new IOException("Unexpected LoadImageW output: "+s);
        return s;
    }
}
