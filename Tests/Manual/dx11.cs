using System; using System.Diagnostics; using System.Runtime.InteropServices;
class P {
 [StructLayout(LayoutKind.Sequential)] struct SCD { public uint W,H,RN,RD,Fmt,Scan,Scaling,SC,SQ,Usage,Count; public IntPtr Wnd; public int Windowed; public uint Effect,Flags; }
 [StructLayout(LayoutKind.Sequential)] struct TD { public uint W,H,Mips,Arr,Fmt,SC,SQ,Usage,Bind,Cpu,Misc; }
 [StructLayout(LayoutKind.Sequential)] struct MAP { public IntPtr Data; public uint Row,Depth; }
 [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr h; public uint m; public IntPtr w,l; public uint t; public int x,y; public uint p; }
 [DllImport("user32",CharSet=CharSet.Unicode)] static extern IntPtr CreateWindowExW(uint ex,string c,string t,uint s,int x,int y,int w,int h,IntPtr a,IntPtr b,IntPtr i,IntPtr p);
 [DllImport("user32")] static extern bool PeekMessageW(out MSG m,IntPtr h,uint a,uint b,uint r);
 [DllImport("user32")] static extern IntPtr DispatchMessageW(ref MSG m);
 [DllImport("d3d11")] static extern int D3D11CreateDeviceAndSwapChain(IntPtr ad,int type,IntPtr sw,uint fl,IntPtr lv,uint n,uint sdk,ref SCD d,out IntPtr sc,out IntPtr dev,out uint level,out IntPtr ctx);
 [DllImport("d3dcompiler_47",CharSet=CharSet.Ansi)] static extern int D3DCompile(string src,IntPtr len,string name,IntPtr def,IntPtr inc,string entry,string target,uint f1,uint f2,out IntPtr code,out IntPtr err);
 delegate int GetBuffer(IntPtr t,uint i,ref Guid g,out IntPtr o); delegate int Present(IntPtr t,uint s,uint f);
 delegate int Create3(IntPtr t,IntPtr r,IntPtr d,out IntPtr o); delegate int CreateTex(IntPtr t,ref TD d,IntPtr i,out IntPtr o);
 delegate int CreateSh(IntPtr t,IntPtr c,IntPtr n,IntPtr l,out IntPtr o); delegate void SetSh(IntPtr t,IntPtr s,IntPtr c,uint n);
 delegate void SetU(IntPtr t,uint v); delegate void SetRT(IntPtr t,uint n,ref IntPtr r,IntPtr d); delegate void SetVP(IntPtr t,uint n,float[] v);
 delegate void Clear(IntPtr t,IntPtr r,float[] c); delegate void Draw(IntPtr t,uint n,uint s); delegate void Copy(IntPtr t,IntPtr d,IntPtr s);
 delegate int MapF(IntPtr t,IntPtr r,uint s,uint ty,uint f,out MAP m); delegate IntPtr Ptr(IntPtr t); delegate void Unmap(IntPtr t,IntPtr r,uint s);
 static T V<T>(IntPtr o,int i){ return (T)(object)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(o),i*IntPtr.Size),typeof(T)); }
 static void C(int hr,string w){ if(hr<0){ Console.WriteLine("HATA "+w+" 0x"+hr.ToString("x8")); Environment.Exit(2);} }
 static IntPtr Sh(string s,string e,string t,out IntPtr len){ IntPtr c,er; int hr=D3DCompile(s,(IntPtr)s.Length,"t",IntPtr.Zero,IntPtr.Zero,e,t,0,0,out c,out er); C(hr,"derleme "+t); len=V<Ptr>(c,4)(c); return V<Ptr>(c,3)(c); }
 static void Main(string[] a){
  int frames=a.Length>0?int.Parse(a[0]):300;
  IntPtr wnd=CreateWindowExW(0,"STATIC","Marasco DirectX 11 denemesi",0x10CF0000,100,100,640,480,IntPtr.Zero,IntPtr.Zero,IntPtr.Zero,IntPtr.Zero);
  SCD d=new SCD{W=640,H=480,Fmt=28,SC=1,Usage=0x20,Count=2,Wnd=wnd,Windowed=1}; IntPtr sc,dev,ctx; uint lv;
  C(D3D11CreateDeviceAndSwapChain(IntPtr.Zero,1,IntPtr.Zero,0,IntPtr.Zero,0,7,ref d,out sc,out dev,out lv,out ctx),"aygıt");
  Console.WriteLine("bit="+IntPtr.Size*8+" seviye=0x"+lv.ToString("x"));
  foreach(ProcessModule m in Process.GetCurrentProcess().Modules) if(m.ModuleName.ToLower()=="d3d11.dll") Console.WriteLine("d3d11 "+m.FileName+" "+new System.IO.FileInfo(m.FileName).Length);
  Guid g=new Guid("6f15aaf2-d208-4e89-9ab4-489535d34f9c"); IntPtr bb; C(V<GetBuffer>(sc,9)(sc,0,ref g,out bb),"tampon");
  IntPtr rt; C(V<Create3>(dev,9)(dev,bb,IntPtr.Zero,out rt),"rtv");
  string src="struct O{float4 p:SV_Position;float3 c:COLOR;};O vs(uint i:SV_VertexID){O o;float2 q[3]={float2(0,0.8),float2(0.8,-0.8),float2(-0.8,-0.8)};o.p=float4(q[i],0,1);o.c=float3(1,0.5,0);return o;}float4 ps(O i):SV_Target{return float4(i.c,1);}";
  IntPtr n; IntPtr vs,ps; IntPtr b=Sh(src,"vs","vs_4_0",out n); C(V<CreateSh>(dev,12)(dev,b,n,IntPtr.Zero,out vs),"vs"); b=Sh(src,"ps","ps_4_0",out n); C(V<CreateSh>(dev,15)(dev,b,n,IntPtr.Zero,out ps),"ps");
  TD td=new TD{W=640,H=480,Mips=1,Arr=1,Fmt=28,SC=1,Usage=3,Cpu=0x20000}; IntPtr st; C(V<CreateTex>(dev,5)(dev,ref td,IntPtr.Zero,out st),"okuma dokusu");
  var sw=Stopwatch.StartNew();
  for(int f=0;f<frames;f++){
   MSG m; while(PeekMessageW(out m,IntPtr.Zero,0,0,1)) DispatchMessageW(ref m);
   V<SetRT>(ctx,33)(ctx,1,ref rt,IntPtr.Zero); V<SetVP>(ctx,44)(ctx,1,new float[]{0,0,640,480,0,1});
   V<Clear>(ctx,50)(ctx,rt,new float[]{0,0,0.5f,1}); V<SetU>(ctx,24)(ctx,4);
   V<SetSh>(ctx,11)(ctx,vs,IntPtr.Zero,0); V<SetSh>(ctx,9)(ctx,ps,IntPtr.Zero,0); V<Draw>(ctx,13)(ctx,3,0);
   if(f==0){ V<Copy>(ctx,47)(ctx,st,bb); MAP mp; C(V<MapF>(ctx,14)(ctx,st,0,1,0,out mp),"map");
    Console.WriteLine("kose="+Marshal.ReadInt32(mp.Data).ToString("x8")+" orta="+Marshal.ReadInt32(mp.Data,(int)(mp.Row*240+320*4)).ToString("x8")); V<Unmap>(ctx,15)(ctx,st,0); }
   C(V<Present>(sc,8)(sc,0,0),"present"); if(f==0) Console.WriteLine("ilk kare "+sw.ElapsedMilliseconds+" ms");
  }
  Console.WriteLine(frames+" kare, "+sw.ElapsedMilliseconds+" ms"); Environment.Exit(0);
 }}
