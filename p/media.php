<?php
declare(strict_types=1);
// Authenticated-by-publication proxy: never accepts filesystem keys, hostnames or user UUIDs from visitors.
function fail(int $status=404): never { http_response_code($status); header('Cache-Control: no-store');header('X-Content-Type-Options: nosniff');exit; }
function fetch_manifest(string $id): ?array {
 $url='https://nlkkadjcbmnympofjtwr.supabase.co/functions/v1/cc-public-profile-media-manifest?id='.rawurlencode($id);
 $ch=curl_init($url);curl_setopt_array($ch,[CURLOPT_RETURNTRANSFER=>true,CURLOPT_CONNECTTIMEOUT=>5,CURLOPT_TIMEOUT=>12,CURLOPT_FOLLOWLOCATION=>false,CURLOPT_HTTPHEADER=>['Accept: application/json']]);
 $raw=curl_exec($ch);$status=curl_getinfo($ch,CURLINFO_HTTP_CODE);curl_close($ch);
 if($status!==200||!is_string($raw)||strlen($raw)>180000)return null;
 $obj=json_decode($raw,true);return is_array($obj)?$obj:null;
}
$id=(string)($_GET['id']??'');$kind=(string)($_GET['kind']??'');$record=(string)($_GET['record']??'');
$uuid='/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/iD';
if(!preg_match($uuid,$id)||!in_array($kind,['photo','cover','gallery','showreel','project','project_thumb','showreel_hls','project_hls'],true))fail();
if(in_array($kind,['gallery','showreel','project','project_thumb','showreel_hls','project_hls'],true)&&!preg_match($uuid,$record))fail();
// Development aliases are served by the cloud API; old aliases keep the existing proxy.
$dev='https://obeddyfaptdyrhjfsedu.supabase.co/functions/v1/cc-public-profile-media-manifest';
$probe=curl_init($dev.'?id='.rawurlencode($id));
curl_setopt_array($probe,[CURLOPT_RETURNTRANSFER=>true,CURLOPT_CONNECTTIMEOUT=>5,CURLOPT_TIMEOUT=>12,CURLOPT_FOLLOWLOCATION=>false]);
$raw=curl_exec($probe);$status=(int)curl_getinfo($probe,CURLINFO_HTTP_CODE);curl_close($probe);
if($status===200){
 $manifest=json_decode((string)$raw,true);
 if(!is_array($manifest)||empty($manifest['media_enabled'])||!in_array($kind,['photo','cover','gallery'],true))fail();
 $ch=curl_init($dev.'?id='.rawurlencode($id).'&kind='.rawurlencode($kind).'&record='.rawurlencode($record));
 curl_setopt_array($ch,[CURLOPT_RETURNTRANSFER=>true,CURLOPT_CONNECTTIMEOUT=>5,CURLOPT_TIMEOUT=>20,CURLOPT_FOLLOWLOCATION=>false]);
 $bytes=curl_exec($ch);$code=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);$type=explode(';',(string)curl_getinfo($ch,CURLINFO_CONTENT_TYPE))[0];curl_close($ch);
 if($code!==200||!is_string($bytes)||!in_array($type,['image/jpeg','image/png','image/webp','image/gif'],true))fail($code===503?503:404);
 header('Content-Type: '.$type);header('Cache-Control: no-store');header('X-Content-Type-Options: nosniff');echo $bytes;exit;
}
if($status!==404)fail($status===403?404:503);
$m=fetch_manifest($id);if(!$m||empty($m['media_enabled']))fail();
$owner=(string)($m['owner_id']??'');$base=(string)($m['media_base']??'');
if(!preg_match($uuid,$owner)||!filter_var($base,FILTER_VALIDATE_URL)||stripos($base,'https://')!==0)fail(503);
$host=(string)(parse_url($base,PHP_URL_HOST)??'');
if(!preg_match('/(?:^|\.)(?:trycloudflare\.com|cineconnect\.cc)$/i',$host))fail(503);
$root='/v1/cc-v4/profiles/'.rawurlencode($owner);
if($kind==='photo'||$kind==='cover'){
 if(empty($m[$kind==='photo'?'profile_photo':'cover_photo']))fail();
 $path=$root.'/photo/'.($kind==='photo'?'profile':'cover');
}else{
 $category=$kind==='gallery'?'photos':(in_array($kind,['showreel','showreel_hls'],true)?'showreels':'projects');
 $ok=false;foreach(($m[$category]??[]) as $row){if(is_array($row)&&($row['id']??null)===$record){$ok=true;break;}}
 if(!$ok)fail();
 $path=match($kind){
  'gallery'=>$root.'/portfolio/'.rawurlencode($record).'/file',
  'showreel'=>$root.'/portfolio/'.rawurlencode($record).'/file',
  'project'=>$root.'/experience/'.rawurlencode($record).'/file',
  'project_thumb'=>$root.'/experience/'.rawurlencode($record).'/thumbnail',
  'showreel_hls'=>$root.'/portfolio/'.rawurlencode($record).'/hls/',
  'project_hls'=>$root.'/experience/'.rawurlencode($record).'/hls/',
 };
}
// Only request the HLS variant filenames produced by the existing V4 pipeline.
$isHls=in_array($kind,['showreel_hls','project_hls'],true);
$isPlaylist=false;
if($isHls){
 $hlsFile=(string)($_GET['file']??'master.m3u8');
 $isPlaylist=($hlsFile==='master.m3u8'||(bool)preg_match('~^v[0-9]{3,4}/index\.m3u8$~D',$hlsFile));
 $isSegment=(bool)preg_match('~^v[0-9]{3,4}/segment_[0-9]{5}\.(?:ts|m4s)$~D',$hlsFile);
 if(!$isPlaylist&&!$isSegment)fail();
 $path.=$hlsFile;
}
if(!function_exists('curl_init'))fail(503);
$url=$base.$path;
$ch=curl_init($url);
$reqHeaders=['Accept: */*','Accept-Encoding: identity'];
// Stream responses as upstream bytes arrive; do not buffer entire large videos in PHP.
while(ob_get_level()>0){@ob_end_flush();}
@ini_set('zlib.output_compression','0');
@ini_set('output_buffering','0');
header('X-Accel-Buffering: no');

if(in_array($kind,['showreel','project'],true)&&isset($_SERVER['HTTP_RANGE'])&&preg_match('/^bytes=\d*-\d*$/',$_SERVER['HTTP_RANGE']))$reqHeaders[]='Range: '.$_SERVER['HTTP_RANGE'];
curl_setopt_array($ch,[CURLOPT_CONNECTTIMEOUT=>7,CURLOPT_TIMEOUT=>180,CURLOPT_FOLLOWLOCATION=>false,CURLOPT_HTTPHEADER=>$reqHeaders,CURLOPT_BUFFERSIZE=>65536]);
$allowed=['content-type','content-length','content-range','accept-ranges','etag','last-modified'];
$httpCode=0;
$playlist='';
// HLS playlists are small; rewrite their relative URLs through the same public-ID
// proxy. This avoids leaking internal owner UUIDs and keeps per-file authorization.
if($isPlaylist){
  curl_setopt($ch,CURLOPT_RETURNTRANSFER,true);
  curl_setopt($ch,CURLOPT_TIMEOUT,22);
}
curl_setopt($ch,CURLOPT_HEADERFUNCTION,static function($c,$line)use(&$httpCode,$allowed,$isPlaylist){
 $trim=trim($line);if(preg_match('~^HTTP/\S+\s+(\d+)~',$trim,$mm)){$httpCode=(int)$mm[1];http_response_code($httpCode);return strlen($line);}
 $split=explode(':',$line,2);if(count($split)===2&&in_array(strtolower(trim($split[0])),$allowed,true)&&!($isPlaylist&&in_array(strtolower(trim($split[0])),['content-length','content-range','content-type'],true)))header(trim($split[0]).':'.trim($split[1]),true);
 return strlen($line);
});
header('X-Content-Type-Options: nosniff');header('Cache-Control: no-store');header('X-CC-Profile-Media: v19-adaptive-video');header('Referrer-Policy: no-referrer');
set_time_limit(0);
if(!$isPlaylist)curl_setopt($ch,CURLOPT_WRITEFUNCTION,static function($c,$data)use(&$httpCode){if($httpCode>=400||$httpCode===0)return strlen($data);echo $data;flush();return strlen($data);});
$ok=curl_exec($ch);$response=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);curl_close($ch);
if($isPlaylist){
 if(!is_string($ok)||$response!==200||strlen($ok)>30000){fail($response>=400&&$response<600?$response:502);}
 $prefix=($hlsFile==='master.m3u8')?'':dirname($hlsFile).'/';
 $lines=preg_split('/\r?\n/',trim($ok));$rewritten=[];
 foreach($lines as $line){
   if($line===''||$line[0]==='#'){$rewritten[]=$line;continue;}
   $relative=$prefix.$line;
   if(!preg_match('~^v[0-9]{3,4}/(?:index\.m3u8|segment_[0-9]{5}\.(?:ts|m4s))$~D',$relative))fail(502);
   $rewritten[]='/p/media.php?id='.rawurlencode($id).'&kind='.rawurlencode($kind).'&record='.rawurlencode($record).'&file='.rawurlencode($relative);
 }
 header('Content-Type: application/vnd.apple.mpegurl');
 header('Content-Length: '.strlen(implode("\n",$rewritten)."\n"));
 header('Cache-Control: private,no-store');
 echo implode("\n",$rewritten)."\n";
 exit;
}
if($ok===false&&$response<200&&!headers_sent())http_response_code(502);
