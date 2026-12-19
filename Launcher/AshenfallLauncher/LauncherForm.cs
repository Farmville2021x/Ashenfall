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
 readonly ProgressBar progress=new(){Width=562,Height=18,Style=ProgressBarStyle.Continuous,Maximum=100};
 readonly Label downloadDetails=new(){AutoSize=false,Text="DOWNLOAD  •  READY",TextAlign=ContentAlignment.MiddleLeft,ForeColor=Color.FromArgb(225,189,131),Font=new Font("Consolas",9,FontStyle.Bold)};
 readonly Label downloadSpeed=new(){AutoSize=false,Text="0.0 MB/s",TextAlign=ContentAlignment.MiddleRight,ForeColor=Color.FromArgb(174,190,191),Font=new Font("Consolas",9,FontStyle.Bold)};
 readonly Button action=new(){Text="▶   ENTER ASHENFALL",Width=252,Height=58,FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand};
 readonly Label build=new(){Text="WINDOWS  •  LIVE BUILD",AutoSize=true};
 readonly Panel overlay=new(){Visible=false,BackColor=Color.FromArgb(23,27,34)};
 readonly Label overlayTitle=new(){AutoSize=false,Font=new Font("Georgia",24,FontStyle.Bold),ForeColor=Color.FromArgb(225,189,131)};
 readonly RichTextBox overlayBody=new(){ReadOnly=true,BorderStyle=BorderStyle.None,BackColor=Color.FromArgb(23,27,34),ForeColor=Color.FromArgb(220,218,205),Font=new Font("Segoe UI",11),ScrollBars=RichTextBoxScrollBars.Vertical,TabStop=false};
 readonly Button newsButton=new(){Text="NEWS",FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand};
 readonly Button notesButton=new(){Text="PATCH NOTES",FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand};
 readonly Button settingsButton=new(){Text="SETTINGS",FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand};
 readonly Button closeOverlay=new(){Text="✕  CLOSE",FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand};
 readonly CheckBox animationToggle=new(){Text="Animated ember background",Checked=true,AutoSize=true,ForeColor=Color.Gainsboro,BackColor=Color.Transparent};
 readonly System.Windows.Forms.Timer ambience=new(){Interval=65};
 readonly Random random=new();
 readonly List<(float X,float Y,float Speed,float Size)> sparks=new();
 float phase;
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
  progress.SetBounds(58,454,560,18);
  downloadDetails.SetBounds(58,476,420,20);
  downloadSpeed.SetBounds(478,476,140,20);
  progress.ForeColor=Color.FromArgb(174,119,64);
  action.SetBounds(624,413,246,59);
  action.BackColor=Color.FromArgb(147,89,43);
  action.ForeColor=Color.FromArgb(255,244,219);
  action.Font=new Font("Segoe UI Semibold",13,FontStyle.Bold);
  action.FlatAppearance.BorderColor=Color.FromArgb(213,157,91);
  action.FlatAppearance.BorderSize=1;
  action.FlatAppearance.MouseOverBackColor=Color.FromArgb(180,108,50);
  action.Click+=async(_,_)=>await UpdateAndLaunch();
  build.SetBounds(60,504,400,25);
  build.Font=new Font("Consolas",9);
  build.ForeColor=Color.FromArgb(148,157,155);
  footer.SetBounds(58,544,800,22);
  footer.Font=new Font("Consolas",8);
  footer.ForeColor=Color.FromArgb(103,115,117);
  Controls.AddRange([status,progress,downloadDetails,downloadSpeed,action,build,footer]);
  var menu=new[]{newsButton,notesButton,settingsButton};
  for(int i=0;i<menu.Length;i++){
   var btn=menu[i];btn.SetBounds(58+i*128,12,120,32);
   btn.BackColor=Color.FromArgb(31,33,38);btn.ForeColor=Color.FromArgb(216,177,117);
   btn.FlatAppearance.BorderSize=0;btn.Font=new Font("Consolas",9,FontStyle.Bold);
   Controls.Add(btn);btn.BringToFront();
  }
  newsButton.Click+=async(_,_)=>await ShowNews();
  notesButton.Click+=async(_,_)=>await ShowPatchNotes();
  settingsButton.Click+=(_,_)=>ShowSettings();
  overlay.SetBounds(43,48,834,335);
  overlay.Padding=new Padding(20);
  overlayTitle.SetBounds(24,19,640,48);
  overlayBody.SetBounds(24,76,780,235);
  closeOverlay.SetBounds(680,18,125,35);
  closeOverlay.BackColor=Color.FromArgb(76,48,40);closeOverlay.ForeColor=Color.Bisque;
  closeOverlay.FlatAppearance.BorderColor=Color.FromArgb(149,103,70);
  closeOverlay.Click+=(_,_)=>overlay.Visible=false;
  overlay.Controls.AddRange([overlayTitle,overlayBody,closeOverlay]);
  Controls.Add(overlay);overlay.BringToFront();
  string prefs=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Ashenfall","launcher-settings.txt");
  try{if(File.Exists(prefs))animationToggle.Checked=File.ReadAllText(prefs).Trim()!="animation=off";}catch{}
  animationToggle.CheckedChanged+=(_,_)=>{
   ambience.Enabled=animationToggle.Checked;
   try{Directory.CreateDirectory(Path.GetDirectoryName(prefs)!);File.WriteAllText(prefs,animationToggle.Checked?"animation=on":"animation=off");}catch{}
   Invalidate();
  };
  for(int i=0;i<36;i++)sparks.Add((random.Next(40,880),random.Next(50,380),0.4f+(float)random.NextDouble()*1.5f,1f+random.Next(1,4)));
  ambience.Tick+=(_,_)=>{phase+=0.022f;for(int i=0;i<sparks.Count;i++){var p=sparks[i];p.Y-=p.Speed;if(p.Y<46){p.Y=382;p.X=random.Next(45,875);}sparks[i]=p;}Invalidate(new Rectangle(40,45,840,344));};
  ambience.Enabled=animationToggle.Checked;
  Shown+=async(_,_)=>await CheckLauncherUpdate();
 }
 async Task ShowNews(){
  ShowOverlay("CHRONICLES  /  NEWS","Loading the latest announcements...");
  try{
   using var response=await Http.GetAsync(ReleasesApi);response.EnsureSuccessStatusCode();
   using var doc=JsonDocument.Parse(await response.Content.ReadAsStringAsync());
   var items=doc.RootElement.EnumerateArray().Take(5).Select(x=>
    (x.GetProperty("name").GetString()??"Ashenfall Update")+"  •  "+x.GetProperty("published_at").GetString()?.Substring(0,10)).ToArray();
   overlayBody.Text=items.Length>0?string.Join("\n\n",items):"The chronicles are quiet. New announcements will appear here.";
  }catch{overlayBody.Text="Unable to load news. Your game can still be played.";}
 }
 async Task ShowPatchNotes(){
  ShowOverlay("THE ARCHIVE  /  PATCH NOTES","Loading the latest patch notes...");
  try{
   using var response=await Http.GetAsync(ReleasesApi);response.EnsureSuccessStatusCode();
   using var doc=JsonDocument.Parse(await response.Content.ReadAsStringAsync());
   var latest=doc.RootElement.EnumerateArray().Where(x=>x.GetProperty("tag_name").GetString()?.StartsWith("build-")==true).OrderByDescending(x=>{var tag=x.GetProperty("tag_name").GetString()??"";return int.TryParse(tag.Split('-').ElementAtOrDefault(1),out var number)?number:-1;}).FirstOrDefault();
   overlayBody.Text=latest.ValueKind==JsonValueKind.Undefined?"No game patch notes published yet.":
    (latest.GetProperty("name").GetString()??"Latest Build")+"\n\n"+(latest.GetProperty("body").GetString()??"No patch notes provided.");
  }catch{overlayBody.Text="Patch notes are temporarily unavailable.";}
 }
 void ShowSettings(){
  ShowOverlay("THE FORGE  /  SETTINGS","Launcher preferences\n\nChanges are saved automatically.");
  animationToggle.Location=new Point(24,163);
  overlay.Controls.Add(animationToggle);animationToggle.BringToFront();
  animationToggle.Visible=true;
 }
 void ShowOverlay(string title,string body){
  animationToggle.Visible=false;
  overlayTitle.Text=title;overlayBody.Text=body;
  overlay.Visible=true;overlay.BringToFront();
 }
 protected override void OnPaint(PaintEventArgs e){
  base.OnPaint(e);
  var g=e.Graphics;g.SmoothingMode=SmoothingMode.AntiAlias;
  using(var bg=new LinearGradientBrush(ClientRectangle,Color.FromArgb(12,18,27),Color.FromArgb(29,23,24),LinearGradientMode.ForwardDiagonal))
   g.FillRectangle(bg,ClientRectangle);
  // Fractured-iron architecture, ember glow and an occult gate emblem.
  using(var glow=new SolidBrush(Color.FromArgb(22,110,65,34)))g.FillEllipse(glow,575,60,310,300);
  using(var hair=new Pen(Color.FromArgb(45,155,119,77),1)){
   for(int i=0;i<10;i++)g.DrawLine(hair,580+i*39,0,370+i*39,407);
   g.DrawLine(hair,40,394,880,394);
   g.DrawLine(hair,40,528,880,528);
   g.DrawRectangle(hair,39,38,842,344);
  }
  if(animationToggle.Checked){
   foreach(var p in sparks){
    int alpha=(int)(100+65*Math.Sin(phase+p.X));
    using var spark=new SolidBrush(Color.FromArgb(Math.Clamp(alpha,25,180),230,133,57));
    g.FillEllipse(spark,p.X,p.Y,p.Size,p.Size);
   }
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
  action.Enabled=false;progress.Value=0;downloadDetails.Text="CHECKING FOR UPDATES";downloadSpeed.Text="";
  try{
   status.Text="Checking latest release...";
   using var response=await Http.GetAsync(ReleasesApi);response.EnsureSuccessStatusCode();
   using var doc=JsonDocument.Parse(await response.Content.ReadAsStringAsync());
   var release=doc.RootElement.EnumerateArray().Where(x=>x.GetProperty("tag_name").GetString()?.StartsWith("build-")==true).OrderByDescending(x=>{var tag=x.GetProperty("tag_name").GetString()??"";return int.TryParse(tag.Split('-').ElementAtOrDefault(1),out var number)?number:-1;}).FirstOrDefault();
   if(release.ValueKind==JsonValueKind.Undefined)throw new InvalidOperationException("No game release is available yet.");
   string version=(release.GetProperty("tag_name").GetString()??"").TrimStart('v');
   var assets=release.GetProperty("assets").EnumerateArray().ToList();
   var zip=assets.FirstOrDefault(a=>(a.GetProperty("name").GetString()??"").Equals("Ashenfall-Windows-x64.zip",StringComparison.OrdinalIgnoreCase));
   var sums=assets.FirstOrDefault(a=>(a.GetProperty("name").GetString()??"").Equals("SHA256SUMS.txt",StringComparison.OrdinalIgnoreCase));
   if(zip.ValueKind==JsonValueKind.Undefined||sums.ValueKind==JsonValueKind.Undefined)throw new InvalidOperationException("Latest release must include Ashenfall-Windows-x64.zip and SHA256SUMS.txt.");
   string versionFile=Path.Combine(install,"version.txt");string installed=File.Exists(versionFile)?File.ReadAllText(versionFile).Trim():"";
   if(installed!=version){
    string zipPath=Path.Combine(Path.GetTempPath(),"ashenfall-update.zip"),stage=install+"_staging";
    status.Text=$"Downloading Ashenfall {version}...";downloadDetails.Text="CONNECTING TO DOWNLOAD SERVER";
    await Download(zip.GetProperty("browser_download_url").GetString()!,zipPath);
    status.Text="VERIFYING GAME DOWNLOAD";
    string sumsText=await Http.GetStringAsync(sums.GetProperty("browser_download_url").GetString()!);
    string expected=FindHash(sumsText,"Ashenfall-Windows-x64.zip");
    string actual;
    await using(var checksumStream=File.OpenRead(zipPath))
     actual=Convert.ToHexString(await SHA256.HashDataAsync(checksumStream));
    if(!CryptographicOperations.FixedTimeEquals(Convert.FromHexString(expected),Convert.FromHexString(actual)))throw new InvalidOperationException("SHA-256 verification failed.");
    status.Text="Installing update...";downloadDetails.Text="EXTRACTING GAME FILES";downloadSpeed.Text="";
    if(Directory.Exists(stage))Directory.Delete(stage,true);Directory.CreateDirectory(stage);
    ZipFile.ExtractToDirectory(zipPath,stage,true);
    string[] entries=Directory.GetFileSystemEntries(stage);string source=entries.Length==1&&Directory.Exists(entries[0])?entries[0]:stage;
    if(!File.Exists(Path.Combine(source,ExeName)))throw new FileNotFoundException("The downloaded archive does not contain Ashenfall.exe.");
    if(Directory.Exists(install))Directory.Delete(install,true);Directory.CreateDirectory(install);
    foreach(string item in Directory.GetFileSystemEntries(source)){string dest=Path.Combine(install,Path.GetFileName(item));if(Directory.Exists(item))Directory.Move(item,dest);else File.Copy(item,dest,true);}
    File.WriteAllText(Path.Combine(install,"version.txt"),version);Directory.Delete(stage,true);File.Delete(zipPath);
   }
   string game=Path.Combine(install,ExeName);if(!File.Exists(game))throw new FileNotFoundException("Ashenfall.exe was not found after installation.");
   status.Text=$"Ashenfall {version} is ready. Launching...";downloadDetails.Text="GAME READY";downloadSpeed.Text="";Process.Start(new ProcessStartInfo(game){WorkingDirectory=install,UseShellExecute=true});status.Text="Game launched.";
  }catch(Exception ex){status.Text="Update failed.";MessageBox.Show(this,ex.Message,"Ashenfall Launcher",MessageBoxButtons.OK,MessageBoxIcon.Error);}
  finally{action.Enabled=true;action.Text="▶   ENTER ASHENFALL";}
 }
 async Task CheckLauncherUpdate(){
  try{
   using var response=await Http.GetAsync(ReleasesApi);
   response.EnsureSuccessStatusCode();
   using var doc=JsonDocument.Parse(await response.Content.ReadAsStringAsync());
   var release=doc.RootElement.EnumerateArray().Where(x=>x.GetProperty("tag_name").GetString()?.StartsWith("launcher-")==true).OrderByDescending(x=>{var tag=x.GetProperty("tag_name").GetString()??"";return int.TryParse(tag.Split('-').ElementAtOrDefault(1),out var number)?number:-1;}).FirstOrDefault();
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
   MessageBox.Show(this,"Automatic launcher update failed: "+ex.Message+"\nDownload the latest AshenfallLauncher.exe from GitHub Releases.", "Launcher Update",MessageBoxButtons.OK,MessageBoxIcon.Warning);
  }
 }
 async Task Download(string url,string path){
  const int workers=8;
  long total=0;
  string endpoint=url;
  for(int attempt=0;attempt<3;attempt++){
   try{
    using var deadline=new CancellationTokenSource(TimeSpan.FromSeconds(12));
    using var probe=new HttpRequestMessage(HttpMethod.Get,url);
    probe.Headers.Range=new RangeHeaderValue(0,0);
    using var reply=await Http.SendAsync(probe,HttpCompletionOption.ResponseHeadersRead,deadline.Token);
    reply.EnsureSuccessStatusCode();
    if(reply.StatusCode==System.Net.HttpStatusCode.PartialContent &&
       reply.Content.Headers.ContentRange is {From:0,To:0,Length:long size}){
     total=size;
     // Reuse the resolved asset URL to avoid a redirect for every piece.
     endpoint=reply.RequestMessage?.RequestUri?.AbsoluteUri??url;
    }
    break;
   }catch(Exception ex) when(attempt<2 && (ex is HttpRequestException or OperationCanceledException)){
    await Task.Delay(500*(attempt+1));
   }
  }
  if(total<1024*1024){await DownloadSingle(url,path);return;}
  const long oldSize=4L*1024*1024;
  long chunkSize=total<=64L*1024*1024?512*1024:1024*1024;
  int count=checked((int)((total+chunkSize-1)/chunkSize));
  string identity=Convert.ToHexString(SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(url+"|"+total)))[..16];
  string directory=path+".chunks-"+identity;
  string pieces=Path.Combine(directory,chunkSize.ToString());
  Directory.CreateDirectory(pieces);
  string Part(int i)=>Path.Combine(pieces,i.ToString("D6")+".part");
  long[] completed=new long[count];
  for(int i=0;i<count;i++){
   long offset=i*chunkSize;
   long expected=Math.Min(chunkSize,total-offset);
   string part=Part(i);
   if(File.Exists(part)&&new FileInfo(part).Length!=expected)File.Delete(part);
   // Keep finished ranges from launcher 14 when upgrading mid-download.
   string legacy=Path.Combine(directory,(offset/oldSize).ToString("D6")+".part");
   if(!File.Exists(part)&&File.Exists(legacy)&&
      new FileInfo(legacy).Length==Math.Min(oldSize,total-offset/oldSize*oldSize)){
    await using var source=File.OpenRead(legacy);
    source.Position=offset%oldSize;
    byte[] data=new byte[checked((int)expected)];
    await source.ReadExactlyAsync(data);
    await File.WriteAllBytesAsync(part+".tmp",data);
    File.Move(part+".tmp",part);
   }
   if(File.Exists(part))completed[i]=expected;
  }
  long initialCompleted=completed.Sum(),networkBytes=0,lastNetwork=0;
  var clock=Stopwatch.StartNew();
  using var meter=new System.Windows.Forms.Timer{Interval=500};
  meter.Tick+=(_,_)=>{
   long current=Interlocked.Read(ref networkBytes);
   double speed=(current-lastNetwork)/1048576d/Math.Max(clock.Elapsed.TotalSeconds,0.001);
   lastNetwork=current;
   clock.Restart();
   ShowDownloadProgress(initialCompleted+current,total,speed);
  };
  ShowDownloadProgress(initialCompleted,total,0);
  using var rescue=CreateHttp();
  int remaining=completed.Count(bytes=>bytes==0);
  var tail=new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
  if(remaining<=3)tail.TrySetResult(true);
  meter.Start();
  try{
   await Parallel.ForEachAsync(Enumerable.Range(0,count),
    new ParallelOptions{MaxDegreeOfParallelism=workers},async (i,stop)=>{
     if(completed[i]>0)return;
     long first=i*chunkSize,to=Math.Min(total-1,first+chunkSize-1);
     string part=Part(i),temp=part+".tmp";
     var sync=new object();
     int received=0;
     byte[] primary=new byte[checked((int)(to-first+1))];
     using var race=CancellationTokenSource.CreateLinkedTokenSource(stop);
     async Task<byte[]> FetchPiece(HttpClient client,byte[] data,int offsetStart,bool backup,CancellationToken token){
      long from=first+offsetStart;
      byte[] buffer=new byte[65536];
      int failures=0;
      while(from<=to){
       long start=from;
       try{
        using var deadline=CancellationTokenSource.CreateLinkedTokenSource(token);
        deadline.CancelAfter(TimeSpan.FromSeconds(12));
        using var request=new HttpRequestMessage(HttpMethod.Get,!backup && failures==0?endpoint:url);
        request.Headers.Range=new RangeHeaderValue(from,to);
        using var response=await client.SendAsync(request,HttpCompletionOption.ResponseHeadersRead,deadline.Token);
        response.EnsureSuccessStatusCode();
        var range=response.Content.Headers.ContentRange;
        if(response.StatusCode!=System.Net.HttpStatusCode.PartialContent ||
           range?.From!=from || range.To!=to || range.Length!=total)
         throw new NotSupportedException("Server did not honor the requested range.");
        await using var input=await response.Content.ReadAsStreamAsync(deadline.Token);
        var window=Stopwatch.StartNew();
        while(from<=to){
         deadline.CancelAfter(TimeSpan.FromSeconds(6));
         int n;
         try{n=await input.ReadAsync(buffer.AsMemory(0,(int)Math.Min(buffer.Length,to-from+1)),deadline.Token);}
         catch(IOException ex){throw new HttpRequestException("Range read interrupted.",ex);}
         if(n==0)throw new EndOfStreamException();
         int offset=checked((int)(from-first));
         buffer.AsSpan(0,n).CopyTo(data.AsSpan(offset));
         from+=n;
         lock(sync){
          if(offset+n>received){
           Interlocked.Add(ref networkBytes,offset+n-received);
           received=offset+n;
          }
         }
         // Reconnect a trickling stream once, then allow slow links to finish.
         if(failures==0 && window.Elapsed.TotalSeconds>=5 && from-start<256*1024 && from<=to)
          throw new TimeoutException();
        }
       }catch(Exception ex) when(!token.IsCancellationRequested && failures<(backup?0:5) &&
           (ex is HttpRequestException or OperationCanceledException or EndOfStreamException or TimeoutException)){
        failures++;
        if(from<=to)await Task.Delay(250*failures,token);
       }
      }
      return data;
     }

     // Only compete for the last three pieces, on an independent connection pool.
     async Task<byte[]> Backup(){
      await tail.Task.WaitAsync(race.Token);
      await Task.Delay(1200,race.Token);
      byte[] copy=new byte[primary.Length];
      int prefix;
      lock(sync){
       prefix=received;
       Array.Copy(primary,copy,prefix);
      }
      return await FetchPiece(rescue,copy,prefix,true,race.Token);
     }
     var normal=FetchPiece(Http,primary,0,false,race.Token);
     var extra=Backup();
     byte[] winner;
     try{
      var firstDone=await Task.WhenAny(normal,extra);
      if(firstDone.IsCompletedSuccessfully)winner=await firstDone;
      else if(firstDone==normal && !tail.Task.IsCompleted)winner=await normal;
      else winner=await (firstDone==normal?extra:normal);
     }finally{
      race.Cancel();
      try{await Task.WhenAll(normal,extra);}catch(Exception){ /* Losing request only. */ }
     }
     await File.WriteAllBytesAsync(temp,winner,stop);
     File.Move(temp,part,true);
     if(Interlocked.Decrement(ref remaining)<=3)tail.TrySetResult(true);
   });
   meter.Stop();
   ShowDownloadProgress(total,total,0);
   status.Text="ASSEMBLING DOWNLOAD";
   downloadSpeed.Text="";
   string combined=path+".assembling";
   await using(var output=new FileStream(combined,FileMode.Create,FileAccess.Write,FileShare.None,1048576,true)){
    for(int i=0;i<count;i++){
     string part=Part(i);
     if(!File.Exists(part))throw new IOException("Missing chunk "+i);
     await using var input=File.OpenRead(part);
     await input.CopyToAsync(output);
    }
   }
   if(new FileInfo(combined).Length!=total)throw new IOException("Assembled archive size mismatch.");
   File.Move(combined,path,true);
   Directory.Delete(directory,true);
   ShowDownloadProgress(total,total,0);
   downloadSpeed.Text="COMPLETE";
  }catch(NotSupportedException){
   meter.Stop();
   status.Text="Switching to resumable single connection...";
   await DownloadSingle(url,path);
  }
 }
 void ShowDownloadProgress(long done,long? total,double speed){
  if(total>0)progress.Value=Math.Clamp((int)(done*100/total.Value),0,100);
  downloadDetails.Text=total>0?$"{done/1048576d:0.0} / {total.Value/1048576d:0.0} MB   •   {progress.Value}%":$"{done/1048576d:0.0} MB downloaded";
  downloadSpeed.Text=$"{speed:0.0} MB/s";
  status.Text="DOWNLOADING GAME FILES";
 }
 async Task DownloadSingle(string url,string path){
  string partial=path+".partial";
  long existing=File.Exists(partial)?new FileInfo(partial).Length:0;
  using var request=new HttpRequestMessage(HttpMethod.Get,url);
  if(existing>0)request.Headers.Range=new RangeHeaderValue(existing,null);
  using var response=await Http.SendAsync(request,HttpCompletionOption.ResponseHeadersRead);
  if(response.StatusCode==System.Net.HttpStatusCode.RequestedRangeNotSatisfiable){
   File.Delete(partial);await DownloadSingle(url,path);return;
  }
  response.EnsureSuccessStatusCode();
  bool resumed=existing>0&&response.StatusCode==System.Net.HttpStatusCode.PartialContent;
  if(!resumed)existing=0;
  long? total=response.Content.Headers.ContentLength is long length?length+existing:null;
  await using var input=await response.Content.ReadAsStreamAsync();
  await using var output=new FileStream(partial,resumed?FileMode.Append:FileMode.Create,FileAccess.Write,FileShare.None,1048576,true);
  byte[] buffer=new byte[1048576];
  long done=existing,lastBytes=done;
  var clock=Stopwatch.StartNew();
  long lastTick=0;
  int n;
  while((n=await input.ReadAsync(buffer))>0){
   await output.WriteAsync(buffer.AsMemory(0,n));
   done+=n;
   if(clock.ElapsedMilliseconds-lastTick>=250){
    double seconds=Math.Max((clock.ElapsedMilliseconds-lastTick)/1000d,0.001);
    ShowDownloadProgress(done,total,(done-lastBytes)/1048576d/seconds);
    lastTick=clock.ElapsedMilliseconds;lastBytes=done;
   }
  }
  await output.FlushAsync();output.Close();
  if(total>0&&done!=total.Value)throw new IOException("Download interrupted. Restart launcher to resume.");
  File.Move(partial,path,true);
  ShowDownloadProgress(done,total,0);
  downloadSpeed.Text="COMPLETE";
 }
 static string FindHash(string text,string filename){foreach(string line in text.Split('\n',StringSplitOptions.RemoveEmptyEntries)){var p=line.Trim().Split((char[]?)null,StringSplitOptions.RemoveEmptyEntries);if(p.Length>=2&&p[^1].TrimStart('*')==filename)return p[0];}throw new InvalidOperationException("Checksum entry is missing.");}
}