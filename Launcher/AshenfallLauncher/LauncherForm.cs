using System.Drawing.Drawing2D;
using System.Diagnostics;
using System.IO.Compression;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text.Json;

namespace AshenfallLauncher;
public sealed class LauncherForm : Form {
 const string Api="https://api.github.com/repos/Farmville2021x/Ashenfall/releases/latest";
 const string ExeName="Ashenfall.exe";
 const string ReleasesApi="https://api.github.com/repos/Farmville2021x/Ashenfall/releases?per_page=30";
 static readonly HttpClient Http=CreateHttp();
 readonly string install=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Ashenfall","Game");
 readonly Label status=new(){AutoSize=false,Text="SYSTEM READY  •  AWAITING COMMAND",TextAlign=ContentAlignment.MiddleLeft};
 readonly ProgressBar progress=new(){Width=562,Height=8,Style=ProgressBarStyle.Continuous};
 readonly Button action=new(){Text="▶   ENTER ASHENFALL",Width=252,Height=58,FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand};
 readonly Label build=new(){Text="WINDOWS  •  LIVE BUILD",AutoSize=true};
 readonly Label footer=new(){Text="ASHENFALL  /  GATEWAY CLIENT                                      EST. 2026",AutoSize=true};
 static HttpClient CreateHttp(){var c=new HttpClient();c.DefaultRequestHeaders.UserAgent.Add(new ProductInfoHeaderValue("AshenfallLauncher","0.4"));return c;}
 public LauncherForm(){
  Text="Ashenfall  |  Gateway";ClientSize=new Size(920,570);
  FormBorderStyle=FormBorderStyle.FixedSingle;MaximizeBox=false;
  StartPosition=FormStartPosition.CenterScreen;BackColor=Color.FromArgb(10,13,19);
  ForeColor=Color.FromArgb(221,218,208);DoubleBuffered=true;
  Font=new Font("Segoe UI",10);
  status.SetBounds(58,420,560,28);
  status.ForeColor=Color.FromArgb(174,190,191);status.BackColor=Color.Transparent;
  status.Font=new Font("Consolas",10,FontStyle.Bold);
  progress.SetBounds(58,454,560,9);
  progress.ForeColor=Color.FromArgb(174,119,64);
  action.SetBounds(624,413,246,59);
  action.BackColor=Color.FromArgb(147,89,43);
  action.ForeColor=Color.FromArgb(255,244,219);
  action.Font=new Font("Segoe UI Semibold",13,FontStyle.Bold);
  action.FlatAppearance.BorderColor=Color.FromArgb(213,157,91);
  action.FlatAppearance.BorderSize=1;
  action.FlatAppearance.MouseOverBackColor=Color.FromArgb(180,108,50);
  action.Click+=async(_,_)=>await UpdateAndLaunch();
  build.SetBounds(60,493,280,25);
  build.Font=new Font("Consolas",9);
  build.ForeColor=Color.FromArgb(148,157,155);
  footer.SetBounds(58,537,800,22);
  footer.Font=new Font("Consolas",8);
  footer.ForeColor=Color.FromArgb(103,115,117);
  Controls.AddRange([status,progress,action,build,footer]);
  Shown+=async(_,_)=>await CheckLauncherUpdate();
 }
 protected override void OnPaint(PaintEventArgs e){
  base.OnPaint(e);
  var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;
  using(var bg=new LinearGradientBrush(ClientRectangle,Color.FromArgb(12,18,27),Color.FromArgb(29,23,24),LinearGradientMode.ForwardDiagonal))
   g.FillRectangle(bg,ClientRectangle);
  // Fractured-iron architecture, ember glow and an occult gate emblem.
  using(var glow=new PathGradientBrush(new[]{new Point(540,40),new Point(920,40),new Point(920,405),new Point(540,405)})){
   glow.CenterColor=Color.FromArgb(52,91,54,37);
   glow.SurroundColors=new[]{Color.FromArgb(0,20,20,24)};
   g.FillRectangle(glow,new Rectangle(540,40,380,365));
  }
  using(var hair=new Pen(Color.FromArgb(45,155,119,77),1)){
   for(int i=0;i<10;i++)g.DrawLine(hair,580+i*39,0,370+i*39,407);
   g.DrawLine(hair,40,394,880,394);
   g.DrawLine(hair,40,528,880,528);
   g.DrawRectangle(hair,39,38,842,344);
  }
  using(var line=new Pen(Color.FromArgb(164,132,83),2)){
   g.DrawLine(line,60,87,135,87);
   g.DrawLine(line,60,343,190,343);
  }
  using(var gold=new SolidBrush(Color.FromArgb(202,157,96)))
  using(var muted=new SolidBrush(Color.FromArgb(155,164,163)))
  using(var white=new SolidBrush(Color.FromArgb(240,226,207)))
  using(var small=new Font("Consolas",10,FontStyle.Bold))
  using(var heading=new Font("Georgia",48,FontStyle.Bold))
  using(var sub=new Font("Georgia",17,FontStyle.Italic)){
   g.DrawString("A  S  H  E  N  F  A  L  L",small,gold,60,56);
   g.DrawString("ENTER THE",heading,white,51,124);
   g.DrawString("FALLEN WORLD",heading,white,51,196);
   g.DrawString("The gate is open. Your legend begins in ash.",sub,muted,60,305);
   g.DrawString("✦   THE GATEWAY",small,gold,602,353);
  }
  var cx=724f;var cy=185f;
  using(var ring=new Pen(Color.FromArgb(172,157,104,63),3))
  using(var faint=new Pen(Color.FromArgb(78,160,115,74),1))
  using(var ember=new Pen(Color.FromArgb(216,191,137,76),4)){
   g.DrawEllipse(ring,cx-116,cy-116,232,232);
   g.DrawEllipse(faint,cx-98,cy-98,196,196);
   g.DrawEllipse(faint,cx-130,cy-130,260,260);
   for(int i=0;i<12;i++){
    double theta=i*Math.PI/6;
    g.DrawLine(ring,cx+(float)Math.Cos(theta)*119,cy+(float)Math.Sin(theta)*119,cx+(float)Math.Cos(theta)*129,cy+(float)Math.Sin(theta)*129);
   }
   var glyph=new PointF[]{new(cx,cy-85),new(cx+68,cy+64),new(cx,cy+29),new(cx-68,cy+64),new(cx,cy-85)};
   g.DrawLines(ember,glyph);
   g.DrawLine(ember,cx-38,cy+13,cx+38,cy+13);
   g.DrawLine(ember,cx-25,cy+51,cx+25,cy+51);
   g.DrawLine(ember,cx,cy-85,cx,cy+76);
  }
 }
 async Task UpdateAndLaunch(){
  action.Enabled=false;progress.Value=0;
  try{
   status.Text="Checking latest release...";
   using var response=await Http.GetAsync(ReleasesApi);response.EnsureSuccessStatusCode();
   using var doc=JsonDocument.Parse(await response.Content.ReadAsStringAsync());
   var release=doc.RootElement.EnumerateArray().FirstOrDefault(x=>x.GetProperty("tag_name").GetString()?.StartsWith("build-")==true);
   if(release.ValueKind==JsonValueKind.Undefined)throw new InvalidOperationException("No game release is available yet.");
   string version=(release.GetProperty("tag_name").GetString()??"").TrimStart('v');
   var assets=release.GetProperty("assets").EnumerateArray().ToList();
   var zip=assets.FirstOrDefault(a=>(a.GetProperty("name").GetString()??"").Equals("Ashenfall-Windows-x64.zip",StringComparison.OrdinalIgnoreCase));
   var sums=assets.FirstOrDefault(a=>(a.GetProperty("name").GetString()??"").Equals("SHA256SUMS.txt",StringComparison.OrdinalIgnoreCase));
   if(zip.ValueKind==JsonValueKind.Undefined||sums.ValueKind==JsonValueKind.Undefined)throw new InvalidOperationException("Latest release must include Ashenfall-Windows-x64.zip and SHA256SUMS.txt.");
   string versionFile=Path.Combine(install,"version.txt");string installed=File.Exists(versionFile)?File.ReadAllText(versionFile).Trim():"";
   if(installed!=version){
    string zipPath=Path.Combine(Path.GetTempPath(),"ashenfall-update.zip"),stage=install+"_staging";
    status.Text=$"Downloading Ashenfall {version}...";
    await Download(zip.GetProperty("browser_download_url").GetString()!,zipPath);
    string sumsText=await Http.GetStringAsync(sums.GetProperty("browser_download_url").GetString()!);
    string expected=FindHash(sumsText,"Ashenfall-Windows-x64.zip");
    await using var checksumStream=File.OpenRead(zipPath);
    string actual=Convert.ToHexString(await SHA256.HashDataAsync(checksumStream));
    if(!CryptographicOperations.FixedTimeEquals(Convert.FromHexString(expected),Convert.FromHexString(actual)))throw new InvalidOperationException("SHA-256 verification failed.");
    status.Text="Installing update...";
    if(Directory.Exists(stage))Directory.Delete(stage,true);Directory.CreateDirectory(stage);
    ZipFile.ExtractToDirectory(zipPath,stage,true);
    string[] entries=Directory.GetFileSystemEntries(stage);string source=entries.Length==1&&Directory.Exists(entries[0])?entries[0]:stage;
    if(!File.Exists(Path.Combine(source,ExeName)))throw new FileNotFoundException("The downloaded archive does not contain Ashenfall.exe.");
    if(Directory.Exists(install))Directory.Delete(install,true);Directory.CreateDirectory(install);
    foreach(string item in Directory.GetFileSystemEntries(source)){string dest=Path.Combine(install,Path.GetFileName(item));if(Directory.Exists(item))Directory.Move(item,dest);else File.Copy(item,dest,true);}
    File.WriteAllText(Path.Combine(install,"version.txt"),version);Directory.Delete(stage,true);File.Delete(zipPath);
   }
   string game=Path.Combine(install,ExeName);if(!File.Exists(game))throw new FileNotFoundException("Ashenfall.exe was not found after installation.");
   status.Text=$"Ashenfall {version} is ready. Launching...";Process.Start(new ProcessStartInfo(game){WorkingDirectory=install,UseShellExecute=true});status.Text="Game launched.";
  }catch(Exception ex){status.Text="Update failed.";MessageBox.Show(this,ex.Message,"Ashenfall Launcher",MessageBoxButtons.OK,MessageBoxIcon.Error);}
  finally{action.Enabled=true;action.Text="▶   ENTER ASHENFALL";}
 }
 async Task CheckLauncherUpdate(){
  try{
   using var response=await Http.GetAsync(ReleasesApi);
   response.EnsureSuccessStatusCode();
   using var doc=JsonDocument.Parse(await response.Content.ReadAsStringAsync());
   var release=doc.RootElement.EnumerateArray().FirstOrDefault(x=>x.GetProperty("tag_name").GetString()?.StartsWith("launcher-")==true);
   if(release.ValueKind==JsonValueKind.Undefined)return;
   var assets=release.GetProperty("assets").EnumerateArray().ToList();
   var exe=assets.FirstOrDefault(x=>x.GetProperty("name").GetString()=="AshenfallLauncher.exe");
   var sums=assets.FirstOrDefault(x=>x.GetProperty("name").GetString()=="LAUNCHER-SHA256SUMS.txt");
   if(exe.ValueKind==JsonValueKind.Undefined||sums.ValueKind==JsonValueKind.Undefined)return;
   string current=Environment.ProcessPath??Application.ExecutablePath;
   if(!File.Exists(current))return;
   string sumsText=await Http.GetStringAsync(sums.GetProperty("browser_download_url").GetString()!);
   string expected=FindHash(sumsText,"AshenfallLauncher.exe");
   await using(var stream=File.OpenRead(current)){
    string actual=Convert.ToHexString(await SHA256.HashDataAsync(stream));
    if(string.Equals(expected,actual,StringComparison.OrdinalIgnoreCase))return;
   }
   status.Text="Updating launcher...";
   string temp=Path.Combine(Path.GetTempPath(),"AshenfallLauncher-"+Guid.NewGuid().ToString("N")+".exe");
   await Download(exe.GetProperty("browser_download_url").GetString()!,temp);
   await using(var stream=File.OpenRead(temp)){
    string actual=Convert.ToHexString(await SHA256.HashDataAsync(stream));
    if(!CryptographicOperations.FixedTimeEquals(Convert.FromHexString(expected),Convert.FromHexString(actual)))
     throw new InvalidOperationException("Launcher update checksum mismatch.");
   }
   // A running Windows executable cannot replace itself. A detached updater
   // waits for this process to exit, swaps the verified file, and restarts it.
   string script=Path.Combine(Path.GetTempPath(),"ashenfall-update-"+Guid.NewGuid().ToString("N")+".ps1");
   string Quote(string v)=>"'"+v.Replace("'","''")+"'";
   string scriptText="$ErrorActionPreference = 'Stop'\n"+
    "$target = "+Quote(current)+"\n"+
    "$source = "+Quote(temp)+"\n"+
    "$pidToWait = "+Environment.ProcessId+"\n"+
    "try { Wait-Process -Id $pidToWait -ErrorAction SilentlyContinue } catch {}\n"+
    "for ($i=0; $i -lt 30; $i++) { try { Move-Item -LiteralPath $source -Destination $target -Force -ErrorAction Stop; Start-Process -FilePath $target -WorkingDirectory (Split-Path $target); exit 0 } catch { Start-Sleep -Seconds 1 } }\n";
   await File.WriteAllTextAsync(script,scriptText);
   var updater=new ProcessStartInfo("powershell.exe"){UseShellExecute=false,CreateNoWindow=true};
   foreach(string arg in new[]{"-NoProfile","-NonInteractive","-ExecutionPolicy","Bypass","-File",script})updater.ArgumentList.Add(arg);
   Process.Start(updater);
   Close();
  }catch(Exception ex){
   status.Text="Launcher update unavailable; current launcher still works.";
   Debug.WriteLine("Launcher self-update: "+ex);
  }
 }
 async Task Download(string url,string path){
  // Keep a partial download so a dropped connection does not restart from zero.
  string partial=path+".partial";
  long existing=File.Exists(partial)?new FileInfo(partial).Length:0;
  using var request=new HttpRequestMessage(HttpMethod.Get,url);
  if(existing>0)request.Headers.Range=new RangeHeaderValue(existing,null);
  using var response=await Http.SendAsync(request,HttpCompletionOption.ResponseHeadersRead);
  if(response.StatusCode==System.Net.HttpStatusCode.RequestedRangeNotSatisfiable){
   File.Delete(partial);
   await Download(url,path);
   return;
  }
  response.EnsureSuccessStatusCode();
  bool resumed=existing>0&&response.StatusCode==System.Net.HttpStatusCode.PartialContent;
  if(!resumed)existing=0;
  long? total=response.Content.Headers.ContentLength is long length?length+existing:null;
  await using var input=await response.Content.ReadAsStreamAsync();
  await using var output=new FileStream(partial,resumed?FileMode.Append:FileMode.Create,FileAccess.Write,FileShare.None,1024*1024,true);
  byte[] buffer=new byte[1024*1024];
  long done=existing;
  var clock=Stopwatch.StartNew();
  long lastBytes=done;
  long lastTick=0;
  int n;
  while((n=await input.ReadAsync(buffer))>0){
   await output.WriteAsync(buffer.AsMemory(0,n));
   done+=n;
   if(clock.ElapsedMilliseconds-lastTick>=250){
    double seconds=Math.Max((clock.ElapsedMilliseconds-lastTick)/1000d,0.001);
    double mbps=(done-lastBytes)/1048576d/seconds;
    if(total>0)progress.Value=Math.Clamp((int)(done*100/total.Value),0,100);
    status.Text=total>0?$"Downloading {done/1048576d:0.0}/{total.Value/1048576d:0.0} MB  ({mbps:0.0} MB/s)":$"Downloading {done/1048576d:0.0} MB  ({mbps:0.0} MB/s)";
    lastTick=clock.ElapsedMilliseconds;
    lastBytes=done;
   }
  }
  await output.FlushAsync();
  output.Close();
  if(total>0&&done!=total.Value)throw new IOException("Download was interrupted. Click Check / Play to resume.");
  File.Move(partial,path,true);
  progress.Value=100;
 }
 static string FindHash(string text,string filename){foreach(string line in text.Split('\n',StringSplitOptions.RemoveEmptyEntries)){var p=line.Trim().Split((char[]?)null,StringSplitOptions.RemoveEmptyEntries);if(p.Length>=2&&p[^1].TrimStart('*')==filename)return p[0];}throw new InvalidOperationException("Checksum entry is missing.");}
}