<?php
declare(strict_types=1);
function e($x):string{return htmlspecialchars((string)$x,ENT_QUOTES|ENT_SUBSTITUTE,'UTF-8');}
function val($a,$k,$d=''):string{return is_array($a)&&is_scalar($a[$k]??null)?(string)$a[$k]:$d;}
function ccNA($v):string{return is_scalar($v)&&trim((string)$v)!==''?(string)$v:'N/A';}
function lst($a):array{return is_array($a)?array_values(array_filter(array_map(static fn($x)=>is_scalar($x)?trim((string)$x):'',$a),static fn($x)=>$x!=='')):[];}
// Presentation only: show readable Title Case labels without changing Supabase values.
function ccLookDisplayLabel(string $value):string{
 $value=trim(preg_replace('/[_\s]+/u',' ',$value)??$value);
 if($value==='')return '';
 return preg_replace_callback('/(^|[\s\-])([a-z])/u',static fn($m)=>$m[1].strtoupper($m[2]),$value)??$value;
}

// Expand ISO language codes for presentation only. Preserve unknown master labels.
function ccLanguageNames(array $codes):array{
 $known=[
  'te'=>'Telugu','en'=>'English','hi'=>'Hindi','kn'=>'Kannada','ta'=>'Tamil',
  'ml'=>'Malayalam','bn'=>'Bengali','mr'=>'Marathi','gu'=>'Gujarati',
  'pa'=>'Punjabi','or'=>'Odia','as'=>'Assamese','ur'=>'Urdu',
  'sa'=>'Sanskrit','ne'=>'Nepali','kok'=>'Konkani','fr'=>'French',
  'de'=>'German','es'=>'Spanish','ar'=>'Arabic','zh'=>'Chinese','ja'=>'Japanese',
  'ko'=>'Korean','ru'=>'Russian'
 ];
 $out=[];
 foreach($codes as $code){
  $key=strtolower(trim((string)$code));
  if($key==='')continue;
  $name=$known[$key]??trim((string)$code);
  // Do not turn an already-saved full name into a code or alter custom labels.
  $out[strtolower($name)]=$name;
 }
 return array_values($out);
}

function api(string $name,string $id,string $project="nlkkadjcbmnympofjtwr"):?array{
 global $ccApiStatus; $ccApiStatus=0;
 if(!function_exists('curl_init'))return null;
 $url='https://'.$project.'.supabase.co/functions/v1/'.$name.'?id='.rawurlencode($id);
 $ch=curl_init($url);curl_setopt_array($ch,[CURLOPT_RETURNTRANSFER=>true,CURLOPT_CONNECTTIMEOUT=>5,CURLOPT_TIMEOUT=>12,CURLOPT_FOLLOWLOCATION=>false,CURLOPT_HTTPHEADER=>['Accept: application/json'],CURLOPT_USERAGENT=>'CineConnectWebProfile/3.0']);
 $raw=curl_exec($ch);$status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);curl_close($ch); $ccApiStatus=$status;
 if($status!==200||!is_string($raw)||strlen($raw)>220000)return null;
 $obj=json_decode($raw,true);return is_array($obj)?$obj:null;
}
header('X-CC-Public-Profile-Release: DirectorsCut-Showreel-R7');
$id=(string)($_GET['id']??'');$valid=(bool)preg_match('/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/iD',$id);
$ccDev='obeddyfaptdyrhjfsedu'; $ccProject=$ccDev;
$p=$valid?api('cc-public-profile-read',$id,$ccDev):null;
if($valid && !$p && $ccApiStatus===404){
 // Check whether the alias belongs to development but is no longer published.
 api('cc-public-profile-media-manifest',$id,$ccDev);
 if($ccApiStatus===404){$ccProject='nlkkadjcbmnympofjtwr';$p=api('cc-public-profile-read',$id,$ccProject);}
}
$ccIsDev=$ccProject===$ccDev;
if(!is_array($p)||val($p,'id')!==$id)$p=null;
$m=$p?api('cc-public-profile-media-manifest',$id,$ccProject):null;
if(!is_array($m)||empty($m['media_enabled']))$m=[];
if(!$p){http_response_code(404);header('Cache-Control: no-store');header('X-Robots-Tag: noindex,nofollow');}else{header($ccIsDev?'Cache-Control: no-store':'Cache-Control: public,max-age=40');}
$name=$p?val($p,'name','Cine Connect Professional'):'Profile unavailable';
$primary='Cinema Professional';$crafts=is_array($p['crafts']??null)?$p['crafts']:[];
foreach($crafts as $r){if(is_array($r)&&!empty($r['primary'])){$primary=ucwords(str_replace('_',' ',val($r,'key','Cinema Professional')));break;}}
// Display the person-facing craft title instead of the internal craft key.
$craftTitles=[
 'acting'=>'Actor','direction'=>'Director','editing'=>'Editor','cinematography'=>'Cinematographer',
 'producer'=>'Producer','music'=>'Music Director','anchors'=>'Anchor','dubbing'=>'Dubbing Artist',
 'costume_design'=>'Costume Designer','event_managers'=>'Event Manager','writers_lyricist'=>'Writer / Lyricist'
];
$craftKey='';
foreach($crafts as $r){if(is_array($r)&&!empty($r['primary'])){$craftKey=val($r,'key');break;}}
if($craftKey==='' && count($crafts)>0 && is_array($crafts[0])){$craftKey=val($crafts[0],'key');}
$craftKey=preg_replace('/^craft_/', '',strtolower($craftKey));
$craftTitle=$craftKey!==''?($craftTitles[$craftKey]??ucwords(str_replace('_',' ',$craftKey))):$primary;
// Multi-craft heading: primary craft first, then every distinct secondary craft.
// Read only from the public-profile API; escape each rendered title in HTML.
$orderedCrafts=[];
foreach($crafts as $c){if(is_array($c)&&!empty($c['primary']))$orderedCrafts[]=$c;}
foreach($crafts as $c){if(is_array($c)&&empty($c['primary']))$orderedCrafts[]=$c;}
$craftHeadingTitles=[];
foreach($orderedCrafts as $c){
  $key=preg_replace('/^craft_/','',strtolower(trim(val($c,'key'))));
  if($key==='')continue;
  $title=$craftTitles[$key]??ucwords(str_replace('_',' ',$key));
  if(!in_array($title,$craftHeadingTitles,true))$craftHeadingTitles[]=$title;
}
if(!$craftHeadingTitles)$craftHeadingTitles=[$craftTitle];
$primaryCraftHeading=array_shift($craftHeadingTitles);
$secondaryCraftHeadings=$craftHeadingTitles;

$loc=implode(', ',array_filter([$p['city']??'',$p['state']??'',$p['country']??'']));
$credits=is_array($p['filmography']??null)?array_values(array_filter($p['filmography'],'is_array')):[];
$gallery=is_array($m['photos']??null)?$m['photos']:[];
$reels=is_array($m['showreels']??null)?$m['showreels']:[];
$projects=is_array($m['projects']??null)?$m['projects']:[];
if($ccIsDev)$reels=array_values(array_filter($reels,static fn($row)=>is_array($row)&&ccEmbed($row['embed']??'')!==''));
$physical=is_array($m['physical']??null)?$m['physical']:[];
// Saved actor casting attributes from the existing public media manifest.
$looks=[
 'Overall Look'=>lst($m['overall_look']??[]),
 'Screen Looks'=>lst($m['screen_looks']??[]),
 'Screen Energy'=>lst($m['screen_energy']??[]),
 'Facial Appearance'=>lst($m['facial_appearance']??[])
];
$hasLooks=(bool)array_filter($looks,static fn($items)=>count($items)>0);
$lang=ccLanguageNames(lst($p['languages']??[]));$skills=lst($p['skills']??[]);$accents=lst($p['accents']??[]);$talents=lst($p['talents']??[]);
$awards=array_values(array_filter($credits,static fn($x)=>trim(val($x,'award'))!==''));
// Public-profile API returns only approved representative and contact preferences.
// Never read or render private phone numbers or email addresses here.
$contact=is_array($p['professional_contact']??null)?$p['professional_contact']:[];
$rep=trim(val($contact,'representative'));
$pref=strtolower(trim(val($contact,'preferred_method')));
$contactLabels=['phone'=>'Phone','email'=>'Email','message'=>'In-app message','in_app'=>'In-app message','whatsapp'=>'WhatsApp','representative'=>'Representative','industry_message'=>'Industry message','industry_messages'=>'Industry message'];
// Only trusted, static SVG paths; selection comes from the approved public manifest.
$ccContactIcons=[
 'phone'=>'<path d="M22 16.9v3a2 2 0 0 1-2.2 2A19.8 19.8 0 0 1 3.1 5.2 2 2 0 0 1 5.1 3h3a2 2 0 0 1 2 1.7l.5 3a2 2 0 0 1-.6 1.8L8.7 10.8a16 16 0 0 0 4.5 4.5l1.3-1.3a2 2 0 0 1 1.8-.6l3 .5a2 2 0 0 1 1.7 2z"/>',
 'email'=>'<rect x="3" y="5" width="18" height="14" rx="2"/><path d="m3 6 9 7 9-7"/>',
 'whatsapp'=>'<path d="M20.5 4.5A10 10 0 0 0 4.1 16.2L3 21l4.9-1.2A10 10 0 0 0 20.5 4.5Z"/><path d="M9 7.5 7.5 8.8c-.6 2.4 3.4 7 6.9 7.7l2-1.4-2.8-2-1.1 1c-1.7-.8-2.8-1.9-3.5-3.5l1-1.1z"/>',
 'in_app'=>'<path d="M21 11.5a8.5 8.5 0 0 1-8.5 8.5H4l1.5-4A8.5 8.5 0 1 1 21 11.5Z"/><path d="M8 10h8M8 14h5"/>',
 'representative'=>'<path d="M4 13v-2a8 8 0 0 1 16 0v2M4 12H3v5h4v-5H4m16 0h1v5h-4v-5h3m0 5c0 3-3 4-7 4"/>',
 'industry_message'=>'<rect x="3" y="7" width="18" height="13" rx="2"/><path d="M8 7V4h8v3M3 12h18M10 12v2h4v-2"/>',
 'unknown'=>'<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="10" r="2"/><path d="M6 16v-1a3 3 0 0 1 6 0v1m3-6h3m-3 4h3"/>'
];
$ccContactIconKey=['message'=>'in_app','industry_messages'=>'industry_message'][$pref]??$pref;
$ccContactIcon=$ccContactIcons[$ccContactIconKey]??$ccContactIcons['unknown'];
$preferredContact=$contactLabels[$pref]??'Not specified';
$industryMessages=($contact['industry_messages']??false)===true;

$url='https://www.cineconnect.cc/p/'.rawurlencode($id);
function mediaLink(string $id,string $kind,string $rid=''):string{return '/p/media.php?id='.rawurlencode($id).'&kind='.rawurlencode($kind).($rid?'&record='.rawurlencode($rid):'');}
function ccEmbed($value):string{if(!is_string($value))return '';return preg_match('~^https://(?:www\.youtube-nocookie\.com/embed/[A-Za-z0-9_-]{11}|www\.instagram\.com/(?:reel|p|tv)/[A-Za-z0-9_-]+/embed/)$~D',$value)?$value:'';}
// Popup format follows the original approved URL, not guessed video dimensions.
function ccShowreelPortrait(array $row):bool {
 $embed=ccEmbed($row['embed']??'');
 if($embed==='')return false;
 // Manifest V2 classifies the original URL before normalization.
 if(($row['aspect_ratio']??null)==='9:16')return true;
 if(($row['aspect_ratio']??null)==='16:9')return false;
 if(preg_match('~^https://www\.instagram\.com/(?:reel|p|tv)/~D',$embed))return true;
 foreach(['url','source_url','media_storage_key','original_url'] as $key){
  $source=trim(val($row,$key));
  if(!filter_var($source,FILTER_VALIDATE_URL))continue;
  $parts=parse_url($source);
  if(!is_array($parts)||strtolower($parts['scheme']??'')!=='https'||isset($parts['user'])||isset($parts['pass']))continue;
  $host=strtolower($parts['host']??'');$path=$parts['path']??'';
  if(in_array($host,['youtube.com','www.youtube.com','m.youtube.com'],true)&&preg_match('~^/shorts/[A-Za-z0-9_-]{11}/?$~D',$path))return true;
 }
 return false;
}
// CC public profile visual fix R1: derive thumbnails only for approved manifest entries.
function ccProjectThumbnail(array $row):string {
 $embed=ccEmbed($row['embed']??'');
 if(preg_match('~^https://www\.youtube-nocookie\.com/embed/([A-Za-z0-9_-]{11})$~D',$embed,$match))
  return 'https://i.ytimg.com/vi/'.$match[1].'/hqdefault.jpg';
 if($embed==='')return '';
 foreach(['thumbnail_url','thumbnail','thumbnailUrl'] as $key){
  $url=$row[$key]??null;
  if(!is_string($url)||!filter_var($url,FILTER_VALIDATE_URL))continue;
  $parts=parse_url($url);$host=strtolower($parts['host']??'');
  if(($parts['scheme']??'')==='https'&&!isset($parts['user'],$parts['pass'])&&!isset($parts['user'])&&!isset($parts['pass'])&&!isset($parts['port'])&&preg_match('~(?:^|\.)(?:cdninstagram\.com|fbcdn\.net)$~D',$host))return $url;
 }
 return '';
}
function socialLink($x):string{if(!is_string($x)||!filter_var($x,FILTER_VALIDATE_URL))return '';return strtolower(parse_url($x,PHP_URL_SCHEME)??'')==='https'?$x:'';}
$socialCraft=implode(' · ',array_values(array_unique(array_filter(array_merge([$primaryCraftHeading],$secondaryCraftHeadings)))));
$socialTitle=$socialCraft!==''?$socialCraft:'Film Professional';
$title=$p?$name.' | '.$socialTitle.' — Cine Connect':'Profile unavailable — Cine Connect';
$desc=$p?'Professional profile of '.$name.' on Cine Connect'.($socialCraft!==''?' — '.$socialCraft:'').($loc!==''?' · '.$loc:'').'. Explore showreels, filmography and professional work.':'This profile is not available';
$ogImage=$p?'https://www.cineconnect.cc/p/card.php?id='.rawurlencode($id):'https://www.cineconnect.cc/p/og-default.png';
?>
<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="theme-color" content="#120a18"><link rel="icon" type="image/x-icon" href="/p/favicon.ico?v=35"><link rel="icon" type="image/png" sizes="32x32" href="/p/favicon-32.png?v=35"><link rel="icon" type="image/png" sizes="192x192" href="/p/favicon-192.png?v=35"><link rel="apple-touch-icon" sizes="180x180" href="/p/apple-touch-icon.png?v=35"><meta name="cc-profile-release" content="DirectorsCut-Showreel-R7"><title><?=e($title)?></title><meta name="description" content="<?=e($desc)?>">
<?php if($p):?><meta property="og:type" content="profile"><meta property="og:site_name" content="Cine Connect"><meta property="og:locale" content="en_IN"><meta property="og:title" content="<?=e($title)?>"><meta property="og:description" content="<?=e($desc)?>"><meta property="og:url" content="<?=e($url)?>"><meta property="og:image" content="<?=e($ogImage)?>"><meta property="og:image:secure_url" content="<?=e($ogImage)?>"><meta property="og:image:type" content="image/png"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="800"><meta name="twitter:card" content="summary_large_image"><meta name="twitter:title" content="<?=e($title)?>"><meta name="twitter:description" content="<?=e($desc)?>"><meta name="twitter:image" content="<?=e($ogImage)?>"><link rel="canonical" href="<?=e($url)?>"><?php else:?><meta name="robots" content="noindex,nofollow"><?php endif; ?>
<!-- Cine Connect typography: UI = Inter, display name = Cinzel. -->
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Cinzel:wght@600;700;800&family=Inter:wght@400;500;600;700;800;900&display=swap" rel="stylesheet">
<style>
:root{--bg:#0c0812;--panel:#1c1324;--border:#52335b;--violet:#ae35ee;--muted:#c5accf;--gold:#f1c98a;--text:#faf2ff;font-family:Inter,system-ui,-apple-system,Segoe UI,sans-serif;color-scheme:dark}*{box-sizing:border-box}html{scroll-behavior:smooth;scroll-padding-top:104px}body{margin:0;color:var(--text);background:radial-gradient(ellipse at 88% 45%,#32134066,transparent 30%),var(--bg)}a{color:inherit;text-decoration:none}button{font:inherit;cursor:pointer}button:focus-visible,a:focus-visible{outline:2px solid var(--gold);outline-offset:4px}img{max-width:100%;object-fit:cover}.wrap{max-width:1430px;margin:auto;padding-inline:32px}.top{position:sticky;top:0;z-index:40;background:#120c1ae9;backdrop-filter:blur(18px);border-bottom:1px solid #512e61}.top-inner{display:flex;align-items:center;justify-content:space-between;gap:22px;min-height:78px}.logo{font-weight:1000;letter-spacing:-1px;font-size:25px;white-space:nowrap}.logo b{color:var(--violet)}.logo small{display:block;font-size:8px;letter-spacing:3px;font-weight:600;color:#c7b0d2}.nav{display:flex;gap:24px;font-size:13px;color:#e5d5eb}.btn{border:1px solid #9b60b6;background:#25152f;color:#fff;border-radius:12px;padding:12px 19px;display:inline-flex;align-items:center;justify-content:center;gap:8px;font-weight:750;font-size:13px}.btn.primary{background:linear-gradient(130deg,#8c17de,#bd35ed);border-color:#bc53f8;box-shadow:0 7px 30px #940cec35}.btn.gold{background:linear-gradient(110deg,#ffe3a7,#cc9c5b);border-color:#caa278;color:#281322}.btn:hover{filter:brightness(1.12)}.hero{position:relative;min-height:435px;isolation:isolate;background:linear-gradient(110deg,#170c22,#391947 55%,#110c17);overflow:hidden;border-bottom:1px solid #854597}.hero-bg{position:absolute;inset:0;z-index:-2;width:100%;height:100%;object-fit:cover;opacity:.45}.hero:after{position:absolute;inset:0;z-index:-1;content:'';background:linear-gradient(90deg,#130b17 2%,#170c23a3 48%,#11091870 100%)}.hero-layout{min-height:435px;display:grid;grid-template-columns:290px 1fr 200px;gap:32px;align-items:end;padding-block:40px}.portrait{width:280px;height:310px;background:linear-gradient(130deg,#713389,#27162f);border:2px solid #d4a5e6;border-radius:24px;box-shadow:0 22px 65px #0009;overflow:hidden;display:flex;align-items:center;justify-content:center;font-size:100px;font-family:Georgia,serif}.portrait img{height:100%;width:100%;object-fit:cover}.eyebrow{font-size:11px;letter-spacing:3px;text-transform:uppercase;color:var(--gold)}h1,h2,h3,p{margin-top:0}.hero h1{font-family:Georgia,serif;font-size:clamp(34px,4vw,62px);line-height:1.05;font-weight:600;margin:14px 0}.verified{font:900 19px system-ui;color:#1de4ae;vertical-align:middle}.meta{color:#ead5eb;font-size:15px;line-height:1.7}.bio{color:#d8c1e1;font-size:14px;line-height:1.65;max-width:770px;display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical;overflow:hidden}.actions{display:flex;flex-wrap:wrap;gap:9px;margin:21px 0 5px}.quick{background:#130a1caa;border:1px solid #6b4479;border-radius:18px;padding:14px}.quick div{padding:13px 5px;border-bottom:1px solid #483052}.quick div:last-child{border:0}.quick strong{display:block;font:600 32px Georgia,serif;color:var(--gold)}.quick small{color:#c6b3ce}.tabs{background:#180f20;border:1px solid #663878;display:flex;overflow-x:auto;scrollbar-width:thin;gap:2px;border-radius:16px;transform:translateY(-18px);position:relative;z-index:2}.tabs a{white-space:nowrap;padding:18px;font-size:13px;color:#ead7f2}.tabs a:hover,.tabs a:first-child{background:#60227f}.layout{display:grid;grid-template-columns:minmax(235px,290px) minmax(0,1fr) minmax(230px,285px);gap:18px;align-items:start}.panel{border:1px solid var(--border);border-radius:18px;background:linear-gradient(135deg,#211529,#150e1d);padding:23px;margin-bottom:18px;min-width:0}.panel h2{font:600 25px Georgia,serif;margin-bottom:17px}.panel h2:before{content:'';display:inline-block;width:4px;height:21px;background:var(--violet);border-radius:3px;margin-right:10px;vertical-align:-3px}.panel p{color:#e1cde8;line-height:1.75;font-size:13px;white-space:pre-wrap}.kv{display:flex;justify-content:space-between;gap:10px;border-bottom:1px solid #49344e;padding:11px 0;font-size:12px}.kv span{color:#bfa9c8}.kv strong{text-align:right;font-weight:650}.chips{display:flex;flex-wrap:wrap;gap:8px}.chip{border:1px solid #67407b;padding:7px 11px;border-radius:99px;background:#34203f;font-size:12px;color:#e7d2ef}.vid{width:100%;border-radius:15px;overflow:hidden;background:linear-gradient(140deg,#4a2d58,#100b14);position:relative;aspect-ratio:16/9;border:1px solid #6c427f}.vid video{height:100%;width:100%;display:block;object-fit:contain;background:#07040a}.notice{height:100%;display:flex;justify-content:center;align-items:center;text-align:center;padding:20px;color:#bca4c7}.media-grid{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:9px}.media-item{border-radius:12px;overflow:hidden;aspect-ratio:4/5;border:1px solid #5f4372;background:#291733;cursor:zoom-in;padding:0}.media-item img{width:100%;height:100%;display:block;transition:transform .2s}.media-item:hover img{transform:scale(1.04)}.clip-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}.clip{border-radius:14px;border:1px solid #613c70;background:#281832;overflow:hidden;cursor:pointer;text-align:left;color:#fff;padding:0}.clip img{display:block;width:100%;aspect-ratio:16/9;object-fit:cover}.clip figcaption{padding:12px;font-size:12px}.clip .thumb{aspect-ratio:16/9;background:linear-gradient(130deg,#5e236f,#23132e);display:grid;place-items:center;position:relative}.clip .play{position:absolute;inset:0;display:grid;place-items:center;font-size:37px;text-shadow:0 1px 12px black}.credits{display:grid;gap:10px}.credit{display:flex;justify-content:space-between;gap:15px;background:#24182d;border:1px solid #493356;padding:14px;border-radius:11px;font-size:13px}.credit small{display:block;margin-top:7px;color:#bdacc6}.credit time{color:var(--gold);font-weight:800}.socials{display:flex;flex-wrap:wrap;gap:8px}.socials a{border:1px solid #684278;border-radius:9px;padding:9px 12px;font-size:12px}.cta{border:1px solid #9a4db4;margin:18px 0;background:radial-gradient(circle at 10% 20%,#75309580,transparent 45%),linear-gradient(90deg,#27102f,#1b1026);padding:38px;border-radius:20px;display:flex;align-items:center;justify-content:space-between;gap:35px}.cta h2{font:600 clamp(28px,3vw,44px) Georgia,serif;margin:10px 0}.cta p{color:#e5d0ea;max-width:730px;line-height:1.6}.footer{padding:35px;text-align:center;font-size:12px;color:#a68cb0}.lightbox{position:fixed;inset:0;z-index:99;background:#08050af4;display:none;align-items:center;justify-content:center;padding:48px}.lightbox.open{display:flex}.lightbox img{max-height:88vh;max-width:95vw;object-fit:contain}.close{position:absolute;top:16px;right:20px;border:1px solid #76518a;border-radius:12px;background:#311a3c;color:white;font-size:28px;padding:5px 14px}.modal-video{width:min(960px,95vw);max-height:85vh}.notfound{padding:130px 20px;text-align:center}.empty{color:#af96b9;font-size:13px;padding:14px}.subheading{color:#c7a7d0;font-size:11px;letter-spacing:2px;text-transform:uppercase;margin:17px 0 10px}@media(max-width:1120px){.hero-layout{grid-template-columns:210px 1fr;align-items:center}.portrait{width:210px;height:250px}.quick{grid-column:1/-1;display:flex;justify-content:space-around}.quick div{border-bottom:0}.layout{grid-template-columns:1fr 1fr}.left{grid-column:1}.center{grid-column:2}.right{grid-column:1/-1;display:grid;grid-template-columns:repeat(2,1fr);gap:18px}.right .panel{margin:0}.nav{display:none}}@media(max-width:720px){.wrap{padding-inline:16px}.hero-layout{display:block;padding-block:25px 48px}.portrait{width:136px;height:164px;float:left;margin:0 16px 14px 0;font-size:58px}.hero h1{font-size:33px}.bio{clear:both}.actions{clear:both}.quick{clear:both;display:flex;gap:8px;overflow:auto}.quick div{min-width:75px}.quick strong{font-size:24px}.tabs{transform:translateY(-12px)}.layout,.right{display:block}.panel{padding:18px}.media-grid{grid-template-columns:repeat(3,1fr)}.clip-grid{grid-template-columns:1fr}.cta{display:block;padding:26px}.cta .btn{margin-top:12px}.logo{font-size:19px}.top-inner{min-height:64px}.top .btn{padding:9px;font-size:11px}}

/* Cine Connect Typography P0 — all components share one UI typeface.
   Cinzel is reserved exclusively for the professional's main name. */
:root { --cc-font-ui: "Inter", "Segoe UI", Arial, sans-serif; --cc-font-display: "Cinzel", Georgia, serif; font-family: var(--cc-font-ui); }
html, body, button, input, select, textarea, nav, .logo, .tag, .btn, .tabs, .panel, .panel h2, .panel h3, .meta, .bio, .quick, .quick strong, .chips, .chip, .kv, .credit, .socials, .cta, .cta h2, .subheading, .footer { font-family:var(--cc-font-ui); }
.hero h1 { font-family: var(--cc-font-display); font-weight: 700; letter-spacing: .005em; overflow-wrap: anywhere; }
.panel h2 { font-size: clamp(20px, 1.65vw, 24px); font-weight: 750; line-height: 1.25; }
.quick strong { font-weight: 800; font-variant-numeric: tabular-nums; }
.btn, .tabs a { font-weight: 650; }
.verified { font-family: var(--cc-font-ui); }
@media(max-width:720px) { .hero h1 { font-size: clamp(26px, 7vw, 35px); line-height:1.13; } }

/* Director's Cut v3: face-safe photographic presentation, no AI alteration. */
:root{--cc-ui:Inter,Segoe UI,Arial,sans-serif;--cc-edge:#60406e}
body{font-family:var(--cc-ui);background:#0f0916}
.wrap{max-width:1460px}
.hero{min-height:345px;background:linear-gradient(125deg,#241321,#2a172f 60%,#16101e)}
.hero-bg{filter:blur(24px) saturate(1.1);transform:scale(1.1);opacity:.34;object-fit:cover;object-position:center 32%}
.cover-safe{position:absolute;inset:0;display:flex;justify-content:flex-end;pointer-events:none;z-index:-1;overflow:hidden}
.cover-safe img{display:block;width:min(55%,750px);height:100%;object-fit:contain;object-position:right center;opacity:.65;mask-image:linear-gradient(90deg,transparent 0%,#000 33%,#000 77%,transparent 100%);-webkit-mask-image:linear-gradient(90deg,transparent 0%,#000 33%,#000 77%,transparent 100%)}
.hero:after{background:linear-gradient(90deg,#100914e8 0%,#100914b0 40%,#11091890 75%,#110918ad 100%)}
.hero-layout{min-height:345px;grid-template-columns:minmax(175px,208px) minmax(0,1fr) 176px;gap:24px;padding-block:30px;align-items:center}
.portrait{width:208px;height:245px;border-radius:20px;background:#291c2c;font:800 76px var(--cc-ui);position:relative;box-shadow:0 20px 70px #0c0713bb}
.portrait img{object-fit:contain;object-position:center center;width:100%;height:100%;background:#251e2a}
.portrait:has(img)::after{content:none}
.hero h1{font-family:var(--cc-ui);font-weight:850;font-size:clamp(30px,3.1vw,48px);letter-spacing:-.018em;line-height:1.07;margin:10px 0}
.eyebrow{font-size:10px;font-weight:650;letter-spacing:2px}
.meta{font-size:13px}.bio{font-size:13px;line-height:1.55}.actions{gap:8px;margin-top:16px}
.btn{padding:11px 15px;font-size:12px;border-radius:10px}
.quick{padding:8px 13px;border-radius:15px}.quick div{padding:10px 4px}.quick strong{font:800 28px var(--cc-ui)}
.tabs{border-radius:12px;transform:translateY(-12px)}.tabs a{padding:14px 13px;font-size:12px}
.layout{grid-template-columns:minmax(225px,275px) minmax(0,1fr) minmax(225px,275px);gap:16px}
.panel{padding:20px;margin-bottom:16px;border-radius:15px}.panel h2{font:750 20px var(--cc-ui);letter-spacing:-.01em}
.panel p{font-size:12px;line-height:1.6}.kv{font-size:11px}.media-grid{grid-template-columns:repeat(4,minmax(0,1fr))}
/* Gallery deliberately uses contain: source's full portrait remains visible. */
.media-item{aspect-ratio:4/3;background:#1a1220}.media-item img{object-fit:contain;object-position:center}
.clip img{object-fit:contain;background:#08070b}
.vid video{object-fit:contain}
.cta{padding:26px 30px;min-height:135px}.cta h2{font:800 25px var(--cc-ui)}
.photo-note{position:absolute;left:8px;bottom:8px;background:#0f091ab8;border-radius:8px;padding:4px 8px;font-size:9px;color:#ddcfea;pointer-events:none}
@media(max-width:1120px){.hero-layout{grid-template-columns:175px 1fr;gap:20px}.portrait{width:175px;height:215px}.quick{grid-column:1/-1;display:flex;justify-content:space-around}.cover-safe img{width:67%}.layout{grid-template-columns:minmax(215px,1fr) minmax(0,1.6fr)}.right{grid-column:1/-1;display:grid;grid-template-columns:repeat(2,1fr);gap:16px}}
@media(max-width:720px){.hero{min-height:0}.hero-layout{display:grid;grid-template-columns:110px 1fr;gap:14px;align-items:start;padding:26px 0 27px}.portrait{width:110px;height:142px;float:none;margin:0;font-size:40px}.hero h1{font-size:clamp(23px,6.5vw,34px)}.meta{font-size:11px}.bio{grid-column:1/-1;clear:none}.actions{grid-column:1/-1;clear:none;margin-top:0}.quick{grid-column:1/-1;clear:none}.quick div{min-width:60px}.quick strong{font-size:19px}.cover-safe img{width:100%;opacity:.32}.cover-safe{inset:0}.layout,.right{display:block}.tabs{transform:translateY(-5px)}.panel{padding:16px}.media-grid{grid-template-columns:repeat(2,minmax(0,1fr))}.cta{padding:22px}.cta h2{font-size:23px}}

/* Cine Connect Director's Cut v5 — compact cinematic statistics, Inter throughout.
   Styles are isolated to the hero statistics panel; all values are server-rendered. */
.quick.cc-stats{display:grid;grid-template-columns:1fr;gap:7px;padding:10px;background:linear-gradient(153deg,rgba(58,29,75,.94),rgba(20,12,32,.96));border:1px solid #8b48a3;border-radius:19px;box-shadow:inset 0 1px 0 #ffffff16,0 16px 42px #09040e73;min-width:0}
.cc-stats .cc-stat{display:grid;grid-template-columns:35px minmax(0,1fr) 13px;align-items:center;gap:9px;padding:9px 7px;border:1px solid #74418780;border-radius:12px;text-decoration:none;color:#f4eafb;background:linear-gradient(120deg,#4c20535b,#1e122a66);min-width:0;transition:background .18s,border-color .18s,transform .18s}
.cc-stats .cc-stat:hover,.cc-stats .cc-stat:focus-visible{background:linear-gradient(110deg,#65236f9a,#2b1739);border-color:#cf7aff;transform:translateY(-1px);outline-offset:2px}
.cc-stats .cc-stat-iconbox{width:35px;height:35px;border:1px solid #ba61e8;border-radius:10px;display:grid;place-items:center;background:linear-gradient(145deg,#652478,#281434);color:#d9a1ff;box-shadow:0 0 13px #a53be733}
.cc-stats .cc-stat-icon{width:21px;height:21px;display:block}
.cc-stats .cc-stat-copy{min-width:0;display:flex;flex-direction:column;gap:1px}
.cc-stats .cc-stat-copy strong{display:block;font-family:var(--cc-font-ui,Inter,system-ui,sans-serif);font-size:25px;font-weight:800;line-height:1.03;letter-spacing:-.035em;color:#f7cc75;font-variant-numeric:tabular-nums}
.cc-stats .cc-stat-copy small{display:block;font-family:var(--cc-font-ui,Inter,system-ui,sans-serif);font-size:10px;line-height:1.25;font-weight:650;color:#f0e0f5;overflow-wrap:anywhere}
.cc-stats .cc-stat-chevron{width:13px;height:13px;color:#d9a1ff}
@media(min-width:1121px){.hero-layout>.cc-stats{grid-column:3}}
@media(min-width:721px) and (max-width:1120px){.hero-layout>.cc-stats{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));grid-column:1/-1}.cc-stats .cc-stat{grid-template-columns:30px minmax(0,1fr) 10px;gap:6px}.cc-stats .cc-stat-iconbox{width:30px;height:30px}}
@media(max-width:720px){.hero-layout>.cc-stats{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));grid-column:1/-1;gap:7px}.cc-stats .cc-stat{padding:9px 7px;grid-template-columns:31px minmax(0,1fr) 10px;gap:6px}.cc-stats .cc-stat-iconbox{width:31px;height:31px}.cc-stats .cc-stat-copy strong{font-size:22px}.cc-stats .cc-stat-copy small{font-size:10px}}

/* Director's Cut v7: non-destructive hero reflow / horizontal metrics */
.hero{min-height:410px;background:#160d1b}
.hero-bg{opacity:.20;object-fit:cover;object-position:center 35%;filter:blur(3px) saturate(.8);transform:scale(1.03)}
.cover-safe{inset:0 0 0 18%;justify-content:center;overflow:hidden}
.cover-safe img{width:100%;height:100%;object-fit:contain;object-position:54% center;opacity:.52;mask-image:linear-gradient(90deg,transparent,#000 33%,#000 72%,transparent);-webkit-mask-image:linear-gradient(90deg,transparent,#000 33%,#000 72%,transparent)}
.hero:after{background:linear-gradient(90deg,#130919f2 0%,#130a1cd9 30%,#130a1cab 56%,#130a1ce8 100%)}
.hero-layout{min-height:410px;display:grid;grid-template-columns:minmax(155px,205px) minmax(300px,1fr) minmax(310px,445px);gap:24px;align-items:center;padding-block:35px}
.hero-layout .portrait{width:100%;height:272px;max-width:205px}
.hero-layout .portrait img{object-fit:contain!important;object-position:center center!important}
.hero h1{font-family:var(--cc-font-ui,Inter,system-ui,sans-serif);font-weight:850;font-size:clamp(28px,3.1vw,49px);line-height:1.08}
.hero-reel{border:1px solid #8b4bad;background:linear-gradient(145deg,#24142fef,#140b20ef);border-radius:19px;padding:12px;box-shadow:0 22px 64px #000a;min-width:0;align-self:center}
.hero-reel-top{font:700 10px Inter,system-ui,sans-serif;color:#f2ccfb;letter-spacing:1.8px;margin:2px 3px 10px}
.reel-dot{display:inline-block;width:7px;height:7px;border-radius:100%;background:#c35aff;box-shadow:0 0 12px #be64f9;margin-right:6px}
.hero-reel video{display:block;width:100%;aspect-ratio:16/9;max-height:270px;object-fit:contain;background:#07040b;border:1px solid #69417b;border-radius:11px}
.hero-reel-label{font-size:11px;color:#d9c4e4;padding:10px 3px 1px;font-family:Inter,system-ui,sans-serif}
.reel-none{aspect-ratio:16/9;display:grid;place-items:center;color:#bda7c9;background:#160d20;border-radius:11px;font:600 13px Inter,system-ui,sans-serif}
.cc-stats-strip{position:relative;z-index:3;margin:16px 0 24px}
.cc-stats-strip .quick.cc-stats{display:grid!important;grid-template-columns:repeat(4,minmax(0,1fr))!important;gap:12px;padding:12px;border-radius:21px;background:linear-gradient(115deg,#23102f,#180f24);border-color:#77418d;box-shadow:inset 0 1px #ffffff17,0 14px 40px #0005}
.cc-stats-strip .cc-stat{grid-template-columns:46px minmax(0,1fr) 14px;gap:12px;padding:13px 12px;border-radius:15px;min-height:88px;background:linear-gradient(120deg,#481f5877,#21122e);border-color:#854eaa78}
.cc-stats-strip .cc-stat-iconbox{width:46px;height:46px;border-radius:13px}
.cc-stats-strip .cc-stat-icon{width:27px;height:27px}
.cc-stats-strip .cc-stat-copy strong{font:800 29px/1 Inter,system-ui,sans-serif;letter-spacing:-.02em;color:#f5cd7f}
.cc-stats-strip .cc-stat-copy small{font:650 12px/1.35 Inter,system-ui,sans-serif;color:#f3e4f8;margin-top:4px}
.cc-stats-strip .cc-stat-chevron{width:14px;height:14px}
.tabs{transform:none;margin-bottom:18px}
@media(max-width:1120px){.hero-layout{grid-template-columns:165px minmax(0,1fr);min-height:0}.hero-layout .portrait{height:235px}.hero-reel{grid-column:1/-1;width:min(100%,640px);justify-self:center}.cc-stats-strip .quick.cc-stats{grid-template-columns:repeat(4,minmax(0,1fr))!important}.cc-stats-strip .cc-stat{grid-template-columns:34px minmax(0,1fr);gap:8px}.cc-stats-strip .cc-stat-iconbox{width:34px;height:34px}.cc-stats-strip .cc-stat-chevron{display:none}}
@media(max-width:720px){.hero-layout{grid-template-columns:110px minmax(0,1fr);gap:14px;padding-block:25px}.hero-layout .portrait{height:155px}.hero-reel{grid-column:1/-1;width:100%}.cover-safe{inset:0}.cover-safe img{width:100%;opacity:.36}.cc-stats-strip{margin:12px 0 16px}.cc-stats-strip .quick.cc-stats{grid-template-columns:repeat(2,minmax(0,1fr))!important;gap:8px;padding:8px}.cc-stats-strip .cc-stat{min-height:74px;padding:10px 8px}.cc-stats-strip .cc-stat-copy strong{font-size:24px}.cc-stats-strip .cc-stat-copy small{font-size:10px}.hero h1{font-size:clamp(21px,6vw,32px)}.actions{gap:6px}.btn{padding:10px 11px}}
@media(max-width:390px){.hero-layout{grid-template-columns:90px minmax(0,1fr)}.hero-layout .portrait{height:135px}}

/* Director's Cut v8 — approved hero composition (only hero and metric tiles). */
.hero{min-height:440px;overflow:hidden;isolation:isolate}
.hero .hero-bg{opacity:.13;filter:blur(13px) saturate(.85);transform:scale(1.06)}
.hero .cover-safe{inset:0 21% 0 13%;justify-content:center;z-index:-1}
.hero .cover-safe img{width:100%;height:100%;object-fit:contain;object-position:46% center;opacity:.80;mask-image:linear-gradient(90deg,transparent 0%,#000 18%,#000 75%,transparent 100%);-webkit-mask-image:linear-gradient(90deg,transparent 0%,#000 18%,#000 75%,transparent 100%)}
.hero:after{background:linear-gradient(90deg,#130b1beb 0%,#190e2290 38%,#130a1b76 63%,#100719ee 88%)}
.hero:before{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;clip-path:polygon(0 0,36% 0,14% 100%,0 100%);background:linear-gradient(130deg,#200d2af5,#210c36d9 60%,#4b1b6e9c);border-right:1px solid #a04acd}
.hero-layout{max-width:1640px;min-height:440px;grid-template-columns:205px minmax(0,1fr) minmax(365px,445px);gap:24px;padding-block:35px;align-items:center}
.hero-info{min-width:0;align-self:center}
.hero-info h1{font-family:var(--cc-font-ui,Inter,system-ui,sans-serif);font-weight:850;font-size:clamp(27px,2.7vw,45px)}
.hero-info .eyebrow{letter-spacing:2px}
.hero-info .actions{margin:12px 0 0}
.hero-reel{grid-column:3;justify-self:end;width:100%;margin:0}
.hero-statistics.cc-stats-strip{margin:24px 0 0}
.hero-statistics .quick.cc-stats{grid-template-columns:repeat(4,minmax(0,1fr))!important;gap:8px;padding:0;background:transparent;border:0;box-shadow:none}
.hero-statistics .cc-stat{grid-template-columns:28px minmax(0,1fr);gap:6px;min-width:0;min-height:86px;padding:9px 7px;background:linear-gradient(135deg,#4c226a9e,#130b20ec);border:1px solid #9c55bd;border-radius:13px;box-shadow:inset 0 1px #ffffff24,0 10px 23px #07030b66}
.hero-statistics .cc-stat-iconbox{width:28px;height:30px;border-radius:8px;border-color:#9b4bb5;box-shadow:0 0 12px #bf64fe24}
.hero-statistics .cc-stat-icon{width:17px;height:17px}
.hero-statistics .cc-stat-chevron{display:none}
.hero-statistics .cc-stat-copy strong{font:800 clamp(20px,2vw,29px)/1 Inter,system-ui,sans-serif;color:#f5cc79}
.hero-statistics .cc-stat-copy small{font:700 9px/1.25 Inter,system-ui,sans-serif;letter-spacing:.055em;text-transform:uppercase;color:#f4e8f5;margin-top:4px}
@media(max-width:1200px){.hero-layout{grid-template-columns:160px minmax(0,1fr) minmax(280px,36%);gap:15px}.hero-layout .portrait{height:220px}.hero-info h1{font-size:clamp(25px,2.8vw,37px)}.hero-statistics .quick.cc-stats{gap:5px}.hero-statistics .cc-stat{grid-template-columns:1fr;justify-items:center;text-align:center;gap:4px;padding:7px 4px;min-height:94px}.hero-statistics .cc-stat-copy small{font-size:8px}}
@media(max-width:860px){.hero-layout{grid-template-columns:140px minmax(0,1fr)}.hero-layout .portrait{height:190px}.hero-reel{grid-column:1/-1;justify-self:center;width:min(100%,650px)}.hero-statistics .cc-stat{grid-template-columns:30px 1fr;justify-items:stretch;text-align:left;min-height:78px}.hero .cover-safe{inset:0 3% 0 15%}.hero-info .actions{margin-top:10px}}
@media(max-width:600px){.hero-layout{grid-template-columns:104px minmax(0,1fr);gap:12px;padding-block:25px}.hero-layout .portrait{height:148px}.hero-info h1{font-size:clamp(22px,5.8vw,31px)}.hero-statistics .quick.cc-stats{grid-template-columns:repeat(2,minmax(0,1fr))!important;gap:7px}.hero-statistics .cc-stat{min-height:66px;grid-template-columns:28px minmax(0,1fr);padding:7px}.hero-statistics .cc-stat-copy strong{font-size:23px}.hero-statistics .cc-stat-copy small{font-size:9px}.hero-statistics.cc-stats-strip{margin:12px 0 0}.hero .cover-safe{inset:0;opacity:.5}.hero:before{clip-path:polygon(0 0,68% 0,20% 100%,0 100%)}.hero-reel{margin-top:8px}}

/* Directors Cut v10: full-page approved cinematic layout; no change to API/media plumbing. */
:root{--cc-ui:Inter,system-ui,sans-serif}
body{font-family:var(--cc-ui);background:#0d0713}
.wrap{max-width:1480px;margin-inline:auto;padding-inline:30px}
.top-inner{min-height:70px}.logo{font-size:23px}
.hero{min-height:0;overflow:hidden;border-bottom:1px solid #b23ee3;box-shadow:0 3px 30px #af23dc40}
.hero-bg,.cover-safe{display:none!important}
.hero-stage{position:absolute;inset:0;z-index:-2;background:linear-gradient(90deg,#1e0c2b 0%,#21092e 51%,#12091b);overflow:hidden}
.hero-stage::before{content:"";position:absolute;inset:0 0 0 43%;background:linear-gradient(90deg,#270b35a5,#0d071127),var(--cc-hero-image,none);background-size:cover;background-position:center 45%;filter:saturate(1.03)}
.hero-stage::after{content:"";position:absolute;inset:0;background:linear-gradient(90deg,#18091ff7 0%,#290b3fe8 35%,#170821bc 52%,transparent 73%);clip-path:polygon(0 0,62% 0,45% 100%,0 100%);border-right:3px solid #cc54ff}
.hero-angle{position:absolute;top:-10%;bottom:-10%;left:53.7%;width:3px;transform:skewX(-22deg);background:linear-gradient(180deg,transparent,#de6dff,#a342fb,transparent);box-shadow:0 0 18px #d14bff;z-index:-1;opacity:.95}
.hero:after,.hero:before{display:none}
.hero .hero-layout{min-height:340px;display:grid!important;grid-template-columns:175px minmax(0,1fr)!important;gap:28px;align-items:center;padding-block:38px;max-width:1480px}
.hero-layout .portrait{width:175px;height:240px;margin:0;border:2px solid #df91ff;border-radius:18px;box-shadow:0 0 24px #ad20e967,0 12px 40px #0009;background:#21152a;overflow:hidden;float:none}
.hero-layout .portrait img{width:100%;height:100%;object-fit:contain;background:#20122b}
.hero-info{max-width:810px;margin:0;min-width:0;z-index:1}
.hero-info .eyebrow{font:750 11px/1.4 var(--cc-ui);letter-spacing:1.7px;color:#ffd77f}
.hero-info h1{font:850 clamp(28px,3.1vw,45px)/1.08 var(--cc-ui);letter-spacing:-.025em;max-width:800px;text-shadow:0 3px 18px #0008;margin:8px 0 12px}
.hero-info .meta{font:500 13px/1.5 var(--cc-ui);color:#f1e0f6}
.hero-info .actions{margin:11px 0 0}.hero-info .btn{padding:9px 15px;background:#26122ed8;border-radius:11px}
.hero-statistics.cc-stats-strip{margin:18px 0 0;max-width:770px}
.hero-statistics .quick.cc-stats{display:grid!important;grid-template-columns:repeat(4,minmax(0,1fr))!important;gap:8px!important}
.hero-statistics .cc-stat{min-height:65px!important;padding:9px!important;display:flex!important;align-items:center!important;justify-content:flex-start;text-align:left!important;gap:8px!important;border:1px solid #ad52dfad;background:linear-gradient(135deg,#3c1653dd,#160d23d9);box-shadow:0 0 12px #9922cd36;border-radius:12px}
.hero-statistics .cc-stat-iconbox{width:33px!important;height:34px!important;flex:0 0 33px;display:flex;align-items:center;justify-content:center;border-radius:9px;border:1px solid #9a4fb8}
.hero-statistics .cc-stat-icon{width:19px!important;height:19px!important}
.hero-statistics .cc-stat-copy{display:flex;flex-direction:column;min-width:0}
.hero-statistics .cc-stat-copy strong{font:800 25px/1 var(--cc-ui);color:#f7ca75}
.hero-statistics .cc-stat-copy small{font:650 10px/1.2 var(--cc-ui);letter-spacing:0;text-transform:none;margin-top:3px;white-space:normal;color:#f5e5f8}
.hero-statistics .cc-stat-chevron{display:none}
.showreel-feature{border:1px solid #ac40d7;box-shadow:0 10px 37px #a424e23c,0 0 13px #e540ff4a,inset 0 1px #e8a2fa56;background:radial-gradient(ellipse at 16% 50%,#5c216c70,transparent 55%),linear-gradient(115deg,#211028,#190d21);border-radius:21px;margin:20px auto 20px;padding:23px 28px;display:grid;grid-template-columns:minmax(220px,.72fr) minmax(0,1.35fr);gap:30px;align-items:center;position:relative;overflow:hidden}
.showreel-feature:after{content:'✦';position:absolute;left:-25px;bottom:-60px;font-size:250px;opacity:.025;pointer-events:none}
.showreel-feature .reel-editorial{padding:8px 12px;position:relative;z-index:1}
.showreel-feature .reel-kicker{font:750 12px var(--cc-ui);letter-spacing:1.8px;color:#f7e9fa}
.showreel-feature .reel-editorial h2{font:850 clamp(32px,4vw,51px)/1.08 var(--cc-ui);letter-spacing:-.03em;margin:14px 0;color:#e9c3f9}
.showreel-feature .reel-editorial h2 em{color:#fff;font-style:normal;display:block}
.showreel-feature .reel-editorial p{font:400 14px/1.7 var(--cc-ui);color:#d8bfe6;max-width:330px}
.showreel-feature .reel-editorial .btn{margin-top:14px}
.showreel-feature .reel-stage{width:100%;min-width:0;background:#0c0813;border:1px solid #cc76dd;border-radius:16px;overflow:hidden;aspect-ratio:16/9;box-shadow:0 18px 55px #0008;display:grid;place-items:center}
.showreel-feature .reel-stage video{width:100%;height:100%;object-fit:contain;background:#08070b;display:block}
.showreel-feature .reel-stage .notice{height:100%}
.tabs{margin:0 0 17px;transform:none!important;position:sticky;top:70px;z-index:30;background:#190e22eb;backdrop-filter:blur(14px);border-radius:13px;box-shadow:0 5px 24px #0006}
.tabs a{padding:14px 13px;font:650 12px var(--cc-ui)}
.cc-main-layout{display:grid;grid-template-columns:minmax(220px,.83fr) minmax(0,1.9fr) minmax(220px,.83fr);gap:14px;align-items:start}
.cc-main-layout>.cc-col{min-width:0;display:flex;flex-direction:column;gap:14px}
.cc-main-layout .panel{margin:0;padding:19px;border:1px solid #633979;border-radius:15px;background:linear-gradient(145deg,#23142c,#140e1b)}
.cc-main-layout .panel h2,.cc-full-panel h2{font:750 20px/1.2 var(--cc-ui);letter-spacing:-.02em;margin-bottom:15px}
.cc-main-layout .panel h2:before,.cc-full-panel h2:before{background:#c23aff}
.cc-main-layout .panel p{line-height:1.58;font-size:13px}
.cc-main-layout .media-grid{grid-template-columns:repeat(4,minmax(0,1fr));gap:9px}
.cc-main-layout .media-item{aspect-ratio:1/1;border-radius:10px}
.cc-main-layout .media-item img{object-fit:contain;background:#23162c}
.cc-main-layout .kv{padding:10px 0;font-size:12px}
.cc-main-layout .chips{gap:6px}.cc-main-layout .chip{padding:6px 10px;font-size:12px}
.cc-filmstrip{display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:9px}
.cc-film-card{min-width:0;display:flex;flex-direction:column;justify-content:flex-end;aspect-ratio:3/4;border-radius:11px;overflow:hidden;border:1px solid #674271;padding:10px 7px;background:linear-gradient(155deg,#462633,#291d34 43%,#100a19);box-shadow:inset 0 -28px 28px #0c071baf;position:relative}
.cc-film-card:nth-child(3n+2){background:linear-gradient(165deg,#28363b,#32272d 60%,#0d0816)}.cc-film-card:nth-child(3n+3){background:linear-gradient(145deg,#4b3823,#311d39 60%,#100a18)}
.cc-film-card strong{font:800 11px/1.25 var(--cc-ui);overflow-wrap:anywhere;text-transform:uppercase;color:#fff}
.cc-film-card small{font:550 10px/1.35 var(--cc-ui);color:#e8d4ec;margin-top:6px}
.cc-film-card time{position:absolute;top:8px;right:8px;padding:3px 6px;border-radius:15px;background:#120b19cc;color:#e8d8ef;font:650 10px var(--cc-ui)}
.cc-film-card.video-available{cursor:pointer}.cc-film-card .play-film{position:absolute;top:40%;left:50%;transform:translate(-50%,-50%);border:1px solid #fff9;background:#1a0e20ad;border-radius:50%;width:32px;height:32px;display:grid;place-items:center}
.cc-film-card .film-thumb{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;opacity:.62}.cc-film-card strong,.cc-film-card small,.cc-film-card time,.cc-film-card .play-film{z-index:1}
.cc-full-panel{margin:16px 0 0;background:radial-gradient(circle at 100% 100%,#81259e66,transparent 25%),linear-gradient(100deg,#271330,#190f22);border:1px solid #9d4cc4;border-radius:17px;padding:25px;box-shadow:0 0 25px #a82acc36}
.cc-looks-grid{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:0;margin-top:20px}
.cc-look-col{padding:7px 20px;min-width:0;border-right:1px solid #7141816a}.cc-look-col:first-child{padding-left:2px}.cc-look-col:last-child{border:0}
.cc-look-col h3{font:750 12px/1.4 var(--cc-ui);letter-spacing:1.2px;text-transform:uppercase;color:#e7a8ff;margin:0 0 14px}
.cc-look-col .chips{gap:7px}.cc-look-col .chip{background:#44234f8c;color:#efe0f5}
.cc-award-line{display:flex;gap:20px;align-items:center;border:1px solid #9c52b5;border-radius:14px;padding:19px;background:linear-gradient(95deg,#351b40,#190f21);min-height:95px}
.cc-award-line .trophy{font-size:42px;line-height:1}.cc-award-line strong{display:block;font:750 17px/1.4 var(--cc-ui)}.cc-award-line small{display:block;color:#d7bddf;margin-top:3px}
.cc-credits-more{margin-top:13px}.cc-credits-more summary{cursor:pointer;color:#dfb3f0;font:650 12px var(--cc-ui);padding:8px}
.cc-credits-more .clip-grid{grid-template-columns:repeat(4,minmax(0,1fr));margin-top:12px}
.cc-credits-more .clip figcaption{font-size:11px}
@media(max-width:1100px){.cc-main-layout{grid-template-columns:minmax(200px,1fr) minmax(0,1.7fr)}.cc-main-layout>.cc-col:last-child{grid-column:1/-1;display:grid;grid-template-columns:repeat(2,minmax(0,1fr))}.cc-filmstrip{grid-template-columns:repeat(3,minmax(0,1fr))}.hero-stage::before{inset:0 0 0 35%}}
@media(max-width:720px){.wrap{padding-inline:15px}.hero .hero-layout{grid-template-columns:90px minmax(0,1fr)!important;min-height:0;gap:13px;padding-block:25px}.hero-layout .portrait{width:90px;height:142px}.hero-info h1{font-size:clamp(20px,5.6vw,29px)}.hero-info .eyebrow{font-size:9px}.hero-info .meta{font-size:11px}.hero-stage::before{inset:0;background-position:64% center;opacity:.33}.hero-stage::after{clip-path:none;background:linear-gradient(90deg,#180a22fa,#251232ad)}.hero-angle{display:none}.hero-statistics .quick.cc-stats{grid-template-columns:repeat(2,minmax(0,1fr))!important}.hero-statistics .cc-stat{min-height:58px!important}.hero-statistics .cc-stat-copy strong{font-size:21px}.hero-statistics .cc-stat-copy small{font-size:10px}.hero-statistics.cc-stats-strip{margin-top:13px}.showreel-feature{grid-template-columns:1fr;padding:16px;gap:12px}.showreel-feature .reel-editorial{padding:0 5px}.showreel-feature .reel-editorial h2{font-size:27px;margin:6px 0}.showreel-feature .reel-editorial p{display:none}.showreel-feature .reel-editorial .btn{margin-top:8px}.tabs{top:64px}.cc-main-layout{display:block}.cc-main-layout>.cc-col{display:flex;gap:13px;margin-bottom:13px}.cc-main-layout>.cc-col:last-child{display:flex}.cc-filmstrip{grid-template-columns:repeat(3,minmax(0,1fr))}.cc-looks-grid{grid-template-columns:repeat(2,minmax(0,1fr));row-gap:24px}.cc-look-col:nth-child(2){border:0}.cc-look-col:nth-child(3){padding-left:2px}.cc-full-panel{padding:18px}.cc-credits-more .clip-grid{grid-template-columns:repeat(2,minmax(0,1fr))}}
@media(max-width:420px){.cc-filmstrip{grid-template-columns:repeat(2,minmax(0,1fr))}.cc-main-layout .media-grid{grid-template-columns:repeat(3,minmax(0,1fr))}.cc-look-col{padding-inline:10px}.cc-look-col h3{font-size:11px}.hero-info .actions .btn{font-size:11px;padding:7px 9px}}

/* Director's Cut v11: compact featured Showreel, desktop height roughly halved. */
@media (min-width: 721px) {
 .showreel-feature{
   grid-template-columns:minmax(0,1fr) minmax(0,440px);
   gap:22px;
   padding:14px 22px;
   min-height:0;
   margin-top:14px;
   margin-bottom:16px;
 }
 .showreel-feature .reel-editorial{padding:4px 10px}
 .showreel-feature .reel-editorial h2{
   font-size:clamp(27px,2.6vw,35px);
   margin:6px 0 8px;
   line-height:1.05;
 }
 .showreel-feature .reel-editorial p{font-size:12px;line-height:1.45;margin-bottom:5px}
 .showreel-feature .reel-editorial .btn{margin-top:8px;padding:9px 15px}
 .showreel-feature .reel-stage{width:100%;max-width:440px;aspect-ratio:16/9;justify-self:end}
}
@media (min-width: 721px) and (max-width: 1050px){
 .showreel-feature{grid-template-columns:minmax(0,1fr) minmax(0,48%)}
}

/* Cine Connect Director's Cut v12 — bright hero and approved uninterrupted full-page flow. */
.hero{background:#21102b;box-shadow:0 7px 30px #8c24b52b}
.hero-stage{background:linear-gradient(90deg,#2d123f 0%,#291037 46%,#141122 100%)}
.hero-stage::before{inset:0 0 0 34%;background-image:linear-gradient(90deg,#32123b12,#10101a08),var(--cc-hero-image,none);background-position:center 45%;background-size:cover;filter:brightness(1.28) saturate(1.18) contrast(1.02)}
.hero-stage::after{background:linear-gradient(90deg,#18091feb 0%,#270b39d4 34%,#190925a2 47%,transparent 73%);clip-path:polygon(0 0,62% 0,47% 100%,0 100%)}
.hero-angle{opacity:.92}
.hero .hero-layout{min-height:330px;padding-block:32px}
.hero-info h1{text-shadow:0 3px 16px #14061bcc}
.cc-main-layout .cc-col:nth-child(2) #gallery{height:100%}
.cc-wide-film{margin-top:16px;padding:20px 24px}
.cc-panel-top{display:flex;justify-content:space-between;align-items:center;gap:15px;margin-bottom:12px}
.cc-panel-top h2{margin:0}
.cc-panel-top small{font:500 13px Inter,system-ui,sans-serif;color:#d4a7ef}
.cc-small-link{font:650 12px Inter,system-ui,sans-serif;color:#dda7f2}
.cc-wide-film .cc-filmstrip{grid-template-columns:repeat(auto-fit,minmax(120px,1fr));gap:12px}
.cc-wide-film .cc-film-card{aspect-ratio:3/4;min-height:178px;max-height:260px}
.cc-bottom-row{display:grid;grid-template-columns:1fr 1fr;gap:16px;margin-top:16px;align-items:stretch}
.cc-bottom-row .cc-full-panel{margin:0;padding:22px;min-width:0}
.cc-contact-grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:0;border:1px solid #593465;border-radius:12px;padding:16px;background:#281730}
.cc-contact-item{display:flex;gap:12px;align-items:center;padding:2px 14px;border-right:1px solid #6c4178;min-width:0}
.cc-contact-item:last-child{border-right:0}
.cc-contact-item>span{font-size:23px;color:#d37bff}
.cc-contact-item small{display:block;color:#c2aacd;font-size:11px;margin-bottom:4px}
.cc-contact-item strong{display:block;font-size:12px;overflow-wrap:anywhere}
.cc-contact-socials{margin-top:12px}
/* Keep the complete hero cover photograph bright without sacrificing name legibility. */
@media(max-width:1100px){.cc-contact-grid{grid-template-columns:1fr;gap:10px}.cc-contact-item{border-right:0;border-bottom:1px solid #654076;padding:6px}.cc-contact-item:last-child{border:0}}
@media(max-width:720px){.hero-stage::before{inset:0;background-position:57% center;filter:brightness(1.17) saturate(1.1);opacity:.62}.hero-stage::after{clip-path:none;background:linear-gradient(90deg,#1c0a26f5 0%,#2b1137c7 65%,#160a21a3)}.cc-wide-film{padding:17px}.cc-wide-film .cc-filmstrip{grid-template-columns:repeat(3,minmax(0,1fr));gap:7px}.cc-wide-film .cc-film-card{min-height:130px}.cc-bottom-row{grid-template-columns:1fr}.cc-contact-grid{grid-template-columns:1fr}}
@media(max-width:420px){.cc-wide-film .cc-filmstrip{grid-template-columns:repeat(2,minmax(0,1fr))}}

/* v12: exact approved first-row composition, Showreel immediately above Gallery in center column. */
.cc-media-center .showreel-feature{margin:0;padding:13px;grid-template-columns:minmax(132px,.7fr) minmax(0,1.5fr);gap:12px;border-radius:15px;min-height:0;align-items:center}
.cc-media-center .showreel-feature .reel-editorial{padding:4px 5px}
.cc-media-center .showreel-feature .reel-kicker{font-size:10px;letter-spacing:1px}
.cc-media-center .showreel-feature .reel-editorial h2{font-size:clamp(20px,2.2vw,30px);margin:6px 0;line-height:1.1}
.cc-media-center .showreel-feature .reel-editorial p{font-size:11px;line-height:1.4;margin:7px 0}
.cc-media-center .showreel-feature .reel-editorial .btn{font-size:11px;padding:8px 10px;margin-top:8px}
.cc-media-center .showreel-feature .reel-stage{max-width:none;width:100%;aspect-ratio:16/9}
.cc-media-center #gallery{height:auto}
.cc-media-center #gallery .cc-panel-top h2{margin:0}
.cc-gallery-toggle{background:none;border:0;color:#e1abff;font:700 12px Inter,system-ui,sans-serif;white-space:nowrap}
.cc-gallery-grid .cc-gallery-extra{display:none}
.cc-gallery-grid.cc-expanded .cc-gallery-extra{display:block}
@media(min-width:721px) and (max-width:1100px){.cc-media-center .showreel-feature{grid-template-columns:1fr}.cc-media-center .showreel-feature .reel-editorial p{display:none}.cc-media-center .showreel-feature .reel-stage{max-width:100%}}
@media(max-width:720px){.cc-media-center .showreel-feature{grid-template-columns:1fr;padding:14px}.cc-media-center .showreel-feature .reel-editorial p{display:block}.cc-media-center .showreel-feature .reel-stage{max-width:none}}

/* v13: gallery-only one-row carousel, aligned with the left Skills & Accents tile. */
@media(min-width:1101px){
 .cc-main-layout{align-items:stretch}
 .cc-main-layout>.cc-col{height:100%}
 .cc-media-center #gallery{flex:1;min-height:0}
}
.cc-media-center #gallery{display:flex;flex-direction:column;min-width:0;overflow:hidden}
.cc-media-center #gallery .cc-panel-top{flex-shrink:0;margin-bottom:12px}
.cc-gallery-next{width:36px;height:36px;display:grid;place-items:center;flex-shrink:0;border:1px solid #9450b0;border-radius:50%;color:#fff;background:#452254;font:700 19px Inter,system-ui,sans-serif;cursor:pointer;transition:background .2s,transform .2s}
.cc-gallery-next:hover{background:#7a249e;transform:translateX(2px)}
.cc-gallery-next:focus-visible{outline:2px solid #efc8ff;outline-offset:3px}
.cc-gallery-window{min-width:0;max-width:100%;overflow-x:auto;overflow-y:hidden;scroll-behavior:smooth;scrollbar-width:none;flex:1;min-height:0;scroll-snap-type:x mandatory}
.cc-gallery-window::-webkit-scrollbar{display:none}
.cc-main-layout .cc-gallery-grid{display:flex;flex-wrap:nowrap;gap:9px;align-items:stretch;height:100%;min-height:140px}
.cc-main-layout .cc-gallery-grid .media-item{flex:0 0 calc((100% - 36px) / 5);height:100%;min-height:140px;max-height:220px;aspect-ratio:auto;scroll-snap-align:start;cursor:zoom-in}
.cc-gallery-grid .media-item img{width:100%;height:100%;object-fit:contain;background:#211327}
.cc-gallery-progress{height:5px;border-radius:8px;background:#51315f;position:relative;width:86px;margin:13px auto 0;flex-shrink:0;overflow:hidden}
.cc-gallery-progress span{position:absolute;height:100%;left:0;background:#b334e8;border-radius:8px;transition:left .12s,width .2s}
@media(min-width:721px) and (max-width:1100px){.cc-main-layout .cc-gallery-grid .media-item{flex-basis:calc((100% - 27px) / 4)}}
@media(max-width:720px){.cc-media-center #gallery{height:auto}.cc-gallery-window{flex:initial}.cc-main-layout .cc-gallery-grid{height:170px;min-height:170px}.cc-main-layout .cc-gallery-grid .media-item{flex-basis:calc((100% - 18px) / 3);min-height:0;max-height:none}}
@media(max-width:430px){.cc-main-layout .cc-gallery-grid .media-item{flex-basis:calc((100% - 9px) / 2)}}

/* v14: MOBILE ONLY. Larger face-safe portrait; no desktop, gallery, data, or video changes. */
@media (max-width:720px) {
  .hero .hero-layout {
    grid-template-columns:136px minmax(0,1fr) !important;
    column-gap:14px !important;
    align-items:center;
  }
  .hero .hero-layout > .portrait {
    width:136px !important;
    height:238px !important;
    max-width:136px !important;
    justify-self:start;
    align-self:center;
    float:none;
  }
  .hero .hero-layout > .portrait img {
    width:100%;height:100%;object-fit:contain !important;
    object-position:center center !important;
  }
  .hero-info {min-width:0;}
}
@media (max-width:390px) {
  .hero .hero-layout {grid-template-columns:118px minmax(0,1fr) !important;column-gap:10px !important;}
  .hero .hero-layout > .portrait {width:118px !important;height:214px !important;max-width:118px !important;}
}

/* v22 mobile ONLY. Actual uploaded cover remains the hero BACKGROUND, never a separate strip.
   Desktop selectors untouched. Existing dynamic video/gallery and access checks untouched. */
.cc-mobile-identity,.cc-mobile-details{display:none}
@media (max-width:720px){
 .hero{overflow:hidden;background:#1c0c28}
 .hero-stage::before{
    inset:0!important;opacity:.62!important;
    background-image:linear-gradient(90deg,#270d3060,#19102744),var(--cc-hero-image,none)!important;
    background-size:cover!important;background-position:center center!important;
    filter:brightness(1.24) saturate(1.13)!important;
 }
 .hero-stage::after{clip-path:none!important;opacity:1!important;
    background:linear-gradient(90deg,#200b2ce5 0%,#23102bcf 47%,#1d1127b9 100%)!important;
    border:0!important}
 .hero .hero-layout{
    display:grid!important;
    grid-template-columns:minmax(118px,36%) minmax(0,1fr)!important;
    column-gap:12px!important;row-gap:12px!important;
    align-items:stretch!important;
    padding-top:24px!important;padding-bottom:25px!important;
 }
 .cc-mobile-identity{display:block;grid-column:1/-1;grid-row:1;min-width:0}
 .cc-mobile-identity .eyebrow{font:750 clamp(10px,2.55vw,12px)/1.4 Inter,system-ui,sans-serif;letter-spacing:1.1px;color:#f3ce83}
 .cc-mobile-identity h1{font:850 clamp(23px,5.5vw,34px)/1.12 Inter,system-ui,sans-serif;letter-spacing:-.035em;margin:7px 0 0;overflow-wrap:anywhere}
 .cc-mobile-identity .verified{font-size:.72em;vertical-align:middle}
 .hero .hero-layout>.portrait{
    grid-column:1;grid-row:2;
    width:100%!important;max-width:none!important;height:auto!important;
    min-height:310px;margin:0!important;
    align-self:stretch!important;justify-self:stretch!important;
    position:relative;border-radius:21px;border:2px solid #e28cff;
 }
 .hero .hero-layout>.portrait img{
    position:absolute!important;inset:0!important;display:block!important;
    width:100%!important;height:100%!important;
    object-fit:cover!important;object-position:center 25%!important;
    background:transparent!important;
 }
 .hero .hero-info{grid-column:2;grid-row:2;min-width:0;align-self:start}
 .hero .hero-info>.eyebrow,.hero .hero-info>h1,.hero .hero-info>.meta{display:none!important}
 .cc-mobile-details{display:grid;gap:7px;margin:0 0 10px;min-width:0}
 .cc-mobile-detail{display:flex;align-items:flex-start;gap:7px;min-width:0;color:#f7e7fb;font:500 clamp(10px,2.35vw,13px)/1.35 Inter,system-ui,sans-serif}
 .cc-mobile-detail>span:last-child{min-width:0;overflow-wrap:anywhere}
 .cc-mobile-detail-icon{width:17px;height:17px;flex:0 0 17px;display:inline-grid;place-items:center;color:#d778fc;margin-top:0}
 .cc-mobile-detail-icon svg{display:block;width:17px;height:17px}
 .cc-mobile-status{color:#44e7aa;font:650 12px/1.3 Inter,system-ui,sans-serif;margin-left:4px}
 .cc-mobile-status>span{font-size:7px;vertical-align:middle;margin-right:5px;color:#f3eaf7}
 .hero .hero-info .actions{margin:8px 0 0!important}
 .hero .hero-info .actions .btn{font-size:clamp(10px,2.4vw,13px);padding:8px 10px}
 .hero-statistics.cc-stats-strip{margin:12px 0 0!important}
 .hero-statistics .quick.cc-stats{grid-template-columns:repeat(2,minmax(0,1fr))!important;gap:7px!important}
 .hero-statistics .cc-stat{min-width:0;min-height:80px!important;display:flex!important;
    flex-direction:column;align-items:flex-start!important;justify-content:center!important;
    gap:3px!important;padding:8px!important}
 .hero-statistics .cc-stat-iconbox{width:25px;height:25px}
 .hero-statistics .cc-stat-copy strong{font-size:clamp(19px,5vw,24px)}
 .hero-statistics .cc-stat-copy small{font-size:clamp(8px,2vw,10px);letter-spacing:0;overflow-wrap:anywhere}
}
@media(max-width:390px){
 .hero .hero-layout{grid-template-columns:minmax(108px,35%) minmax(0,1fr)!important;column-gap:9px!important}
 .hero .hero-layout>.portrait{width:100%!important;max-width:none!important;height:auto!important;min-height:320px}
 .cc-mobile-detail{font-size:10px;gap:5px}
 .cc-mobile-detail-icon,.cc-mobile-detail-icon svg{width:15px;height:15px;flex-basis:15px}
}


/* v23: cover-photo strip as in the approved mobile reference; desktop completely untouched. */
.cc-mobile-cover { display:none; }
@media (max-width:720px) {
  .hero { overflow:hidden!important; }
  .cc-mobile-cover {
    display:block;
    width:100%;
    height:clamp(155px,25vw,210px);
    position:relative;
    z-index:1;
    background-image:var(--cc-mobile-cover,linear-gradient(125deg,#32143f,#5f2f69,#24132c));
    background-position:center 40%;
    background-repeat:no-repeat;
    background-size:cover;
  }
  .cc-mobile-cover::after {
    content:"";position:absolute;inset:0;
    background:linear-gradient(180deg,#15091800 48%,#210e28a3 100%);
    pointer-events:none;
  }
  .hero .hero-layout {
    position:relative;z-index:2;
    margin-top:-4px;
    padding-left:15px!important;
    padding-right:15px!important;
    background:linear-gradient(105deg,#2a1038f5,#23132fe8 62%,#1e152edc);
    border-radius:21px 21px 0 0;
    border-top:1px solid #ad58d5;
  }
  .hero-stage::before {opacity:.14!important;}
}


/* CineConnect-MobilePortraitStats-v24: MOBILE-ONLY layout. Portrait 30% wider relative to v23 (36% -> 46.8%).
   Preserve desktop media, existing cover strip, IDs, data and public access rules. */
.cc-stat-label-mobile {display:none}
@media (max-width:720px) {
  .hero .hero-layout {
    grid-template-columns:minmax(0,46.8%) minmax(0,1fr)!important;
    column-gap:9px!important;
  }
  .hero .hero-layout>.portrait {width:100%!important;max-width:none!important;}
  .hero .hero-info {min-width:0!important;}
  .hero-statistics .quick.cc-stats {
    display:grid!important;
    grid-template-columns:repeat(2,minmax(0,1fr))!important;
    gap:5px!important;
    padding:0!important;
  }
  .hero-statistics .cc-stat {
    padding:6px 5px!important;
    min-height:73px!important;
    gap:3px!important;
    min-width:0!important;
  }
  .hero-statistics .cc-stat-iconbox {width:22px!important;height:22px!important;}
  .hero-statistics .cc-stat-copy strong {font-size:clamp(18px,4.8vw,24px)!important;line-height:1.06!important;}
  .hero-statistics .cc-stat-copy small {font-size:clamp(8px,1.85vw,10px)!important;line-height:1.12!important;overflow-wrap:normal!important;word-break:normal!important;}
  .hero-statistics .cc-stat:last-child {display:none!important;}
  .cc-stat-label-desktop {display:none!important;}
  .cc-stat-label-mobile {display:inline!important;}
}
@media (max-width:390px) {
  .hero .hero-layout {grid-template-columns:minmax(0,45.5%) minmax(0,1fr)!important;column-gap:7px!important;}
  .hero-statistics .cc-stat {padding:5px 4px!important;}
}

/* v25: ONLY the three visible mobile stats change. No desktop changes. */
.cc-stat-mobile-icon{display:none}
@media(max-width:720px){
 .hero-statistics .quick.cc-stats{grid-template-columns:repeat(2,minmax(0,1fr))!important;gap:5px!important}
 .hero-statistics .cc-stat:not(:last-child){
   min-height:43px!important;height:auto!important;padding:5px 4px!important;
   display:grid!important;grid-template-columns:25px minmax(0,1fr)!important;
   gap:4px!important;align-items:center!important;text-align:left!important;
   justify-content:stretch!important;
 }
 .hero-statistics .cc-stat-iconbox{height:27px!important;width:25px!important;min-width:25px!important;flex:0 0 25px!important;display:flex!important;align-items:center!important;justify-content:center!important}
 .hero-statistics .cc-stat-desktop-icon{display:none!important}
 .hero-statistics .cc-stat-mobile-icon{display:inline-flex!important;align-items:center!important;justify-content:center!important;width:19px;height:19px;color:#e08cff}
 .hero-statistics .cc-stat-mobile-icon svg{width:19px;height:19px;display:block}
 .hero-statistics .cc-stat-copy{display:flex!important;flex-direction:column-reverse!important;align-items:flex-start!important;justify-content:center!important;gap:1px!important;min-width:0!important}
 .hero-statistics .cc-stat-copy strong{font:800 clamp(15px,4vw,20px)/1 Inter,system-ui,sans-serif!important;color:#f7ca75!important}
 .hero-statistics .cc-stat-copy small{font:700 clamp(8px,2vw,10px)/1.15 Inter,system-ui,sans-serif!important;margin:0!important;white-space:nowrap!important;overflow:visible!important;letter-spacing:0!important;text-transform:none!important}
 .hero-statistics .cc-stat:last-child{display:none!important}
}

/* v26 — approved DESKTOP hero layout. Mobile <=720px deliberately untouched.
   Cover remains the genuine published cover image through --cc-hero-image. */
@media (min-width: 901px) {
  .hero {min-height:0!important;}
  .hero-stage {background:linear-gradient(90deg,#1d0b29 0%,#24112e 48%,#141121 100%)!important;}
  .hero-stage::before {
    inset:0 0 0 42%!important;
    background-image:linear-gradient(90deg,#25132a44,#06040b0b 60%),var(--cc-hero-image,none)!important;
    background-size:cover!important;background-position:center 44%!important;
    filter:brightness(1.12) saturate(1.08)!important;opacity:1!important;
  }
  .hero-stage::after {
    clip-path:polygon(0 0,57% 0,47% 100%,0 100%)!important;
    background:linear-gradient(90deg,#1d0c29 0%,#210c30ee 65%,#291037d9 100%)!important;
    border-right:0!important;
  }
  .hero-angle {left:51.8%!important;opacity:.94!important;}
  .hero .hero-layout {
    max-width:1480px!important;grid-template-columns:175px minmax(0,560px)!important;
    min-height:350px!important;gap:26px!important;padding-block:29px!important;
    align-items:center!important;
  }
  .hero-layout .portrait {width:175px!important;height:245px!important;align-self:center!important;}
  .hero-info {
    display:grid!important;grid-template-columns:minmax(0,225px) minmax(0,315px)!important;
    grid-template-areas:'eyebrow eyebrow' 'name name' 'details stats' 'actions stats'!important;
    column-gap:12px!important;row-gap:0!important;
    max-width:560px!important;align-self:center!important;
  }
  .hero-info>.eyebrow {grid-area:eyebrow!important;font-size:10px!important;letter-spacing:1.1px!important;}
  .hero-info>h1 {grid-area:name!important;font-size:clamp(28px,2.65vw,41px)!important;margin:4px 0 8px!important;white-space:normal!important;}
  .hero-info>.meta {display:none!important;}
  .hero .hero-info .cc-mobile-details {grid-area:details!important;display:grid!important;gap:4px!important;margin:0!important;align-self:start!important;}
  .hero .hero-info .cc-mobile-detail {display:flex!important;align-items:center!important;gap:7px!important;font:500 11.5px/1.38 Inter,system-ui,sans-serif!important;color:#f5e6f8!important;}
  .hero .hero-info .cc-mobile-detail-icon {width:16px!important;height:16px!important;flex:0 0 16px!important;display:inline-grid!important;place-items:center!important;color:#d778fc!important;}
  .hero .hero-info .cc-mobile-detail-icon svg {width:16px!important;height:16px!important;display:block!important;}
  .hero .hero-info .cc-mobile-status {display:block!important;font:700 12px/1.4 Inter,system-ui,sans-serif!important;margin:3px 0 0 4px!important;color:#39e3a6!important;}
  .hero .hero-info .actions {grid-area:actions!important;align-self:end!important;margin:7px 0 0!important;}
  .hero .hero-info .actions .btn {padding:7px 12px!important;font-size:11px!important;}
  .hero .hero-statistics.cc-stats-strip {grid-area:stats!important;min-width:0!important;max-width:315px!important;margin:4px 0 0!important;align-self:center!important;justify-self:start!important;}
  .hero .hero-statistics .quick.cc-stats {display:grid!important;grid-template-columns:repeat(2,minmax(0,1fr))!important;gap:7px!important;}
  .hero .hero-statistics .cc-stat {min-width:0!important;min-height:63px!important;padding:8px!important;display:flex!important;gap:8px!important;align-items:center!important;}
  .hero .hero-statistics .cc-stat:nth-child(4) {display:none!important;}
  .hero .hero-statistics .cc-stat-iconbox {width:36px!important;height:36px!important;flex:0 0 36px!important;}
  .hero .hero-statistics .cc-stat-desktop-icon {display:none!important;}
  .hero .hero-statistics .cc-stat-mobile-icon {display:inline-flex!important;align-items:center!important;justify-content:center!important;color:#df81ff!important;}
  .hero .hero-statistics .cc-stat-mobile-icon svg {width:23px!important;height:23px!important;display:block!important;}
  .hero .hero-statistics .cc-stat-copy {display:flex!important;flex-direction:column-reverse!important;align-items:flex-start!important;gap:2px!important;}
  .hero .hero-statistics .cc-stat-copy strong {font:850 24px/1 Inter,system-ui,sans-serif!important;color:#f6c76d!important;}
  .hero .hero-statistics .cc-stat-copy small {font:700 11px/1.2 Inter,system-ui,sans-serif!important;white-space:nowrap!important;margin:0!important;letter-spacing:0!important;text-transform:none!important;}
  .hero .cc-stat-label-desktop {display:none!important;}
  .hero .cc-stat-label-mobile {display:inline!important;}
}
/* v27: tighten desktop stats beside the profile text, within the dark side of the diagonal.
   No mobile rules, markup, data mapping, media code or desktop cover geometry changed. */
@media (min-width:901px) and (max-width:1100px){
 .hero .hero-layout{grid-template-columns:145px minmax(0,510px)!important;gap:17px!important;}
 .hero-layout .portrait{width:145px!important;height:223px!important;}
 .hero-info{grid-template-columns:minmax(0,210px) minmax(0,282px)!important;column-gap:10px!important;max-width:510px!important;}
 .hero .hero-statistics.cc-stats-strip{max-width:282px!important;}
 .hero .hero-statistics .cc-stat{padding:6px!important;gap:5px!important;}
 .hero .hero-statistics .cc-stat-iconbox{width:30px!important;height:30px!important;flex-basis:30px!important;}
 .hero .hero-info>h1{font-size:clamp(24px,3vw,34px)!important;}
}
/* Intermediate tablets keep a clean desktop-style layout with no clipping. */
@media (min-width:721px) and (max-width:900px) {
  .hero .hero-layout {grid-template-columns:160px minmax(0,1fr)!important;gap:20px!important;min-height:350px!important;}
  .hero-layout .portrait {width:160px!important;height:230px!important;}
  .hero .hero-info .cc-mobile-details {display:grid!important;gap:5px!important;margin:8px 0!important;}
  .hero .hero-info .cc-mobile-detail {display:flex!important;gap:7px!important;font:500 11px/1.4 Inter,system-ui,sans-serif!important;}
  .hero .hero-info .cc-mobile-detail-icon {display:inline-grid!important;width:17px!important;height:17px!important;flex:0 0 17px!important;color:#d778fc!important;}
  .hero .hero-info .cc-mobile-detail-icon svg {width:17px!important;height:17px!important;}
  .hero .hero-info .cc-mobile-status {display:block!important;color:#39e3a6!important;margin:5px!important;}
  .hero .hero-info>.meta {display:none!important;}
  .hero .hero-statistics .quick.cc-stats {grid-template-columns:repeat(3,minmax(0,1fr))!important;}
  .hero .hero-statistics .cc-stat:nth-child(4){display:none!important;}
  .hero .hero-statistics .cc-stat-desktop-icon {display:none!important;}
  .hero .hero-statistics .cc-stat-mobile-icon {display:inline-flex!important;color:#df81ff!important;}
  .hero .hero-statistics .cc-stat-mobile-icon svg {width:18px;height:18px;}
  .hero .cc-stat-label-desktop {display:none!important;}.hero .cc-stat-label-mobile {display:inline!important;}
}


/* v28: only the Supabase primary craft heading changes; hero and mobile layout retained. */
.hero .cc-craft-heading{font-style:italic!important;font-weight:900!important;text-transform:none!important;letter-spacing:.02em!important;font-size:33px!important;line-height:1.12!important;overflow-wrap:anywhere}
@media(max-width:720px){.hero .cc-craft-heading{font-size:clamp(30px,7.65vw,36px)!important;line-height:1.12!important}}

/* v30: multi-craft headings in BOTH mobile and desktop, no other layout changes. */
.hero .cc-craft-heading .cc-craft-primary{font-size:1em;font-weight:900;font-style:italic}
.hero .cc-craft-heading .cc-craft-secondary{font-size:.68em;font-weight:800;font-style:italic;letter-spacing:0;white-space:normal}

/* v33: mobile-only hero image readiness overlay; no layout or desktop changes. */
@media (max-width:720px) {
  #profile-hero {position:relative!important;}
  #profile-hero .cc-mobile-media-loading {
    position:absolute;inset:0;z-index:40;display:flex;flex-direction:column;
    align-items:center;justify-content:center;gap:14px;
    background:linear-gradient(155deg,#1d0d28 0%,#291332 65%,#120a1d 100%);
    color:#f7e7fc;text-align:center;padding:28px;
    transition:opacity .28s ease,visibility .28s ease;
  }
  #profile-hero .cc-mobile-media-loading.cc-ready {
    opacity:0;visibility:hidden;pointer-events:none;
  }
  #profile-hero .cc-mobile-loading-spinner {
    width:46px;height:46px;border-radius:50%;border:4px solid #8c4da64d;
    border-top-color:#df79ff;animation:cc-mobile-media-spin .8s linear infinite;
  }
  #profile-hero .cc-mobile-loading-label {font:700 17px/1.3 Inter,system-ui,sans-serif;}
  #profile-hero .cc-mobile-loading-sub {font:400 12px/1.5 Inter,system-ui,sans-serif;color:#ceb1d9;}
  @keyframes cc-mobile-media-spin {to{transform:rotate(360deg)}}
  @media(prefers-reduced-motion:reduce){#profile-hero .cc-mobile-loading-spinner{animation-duration:2s}}
}
@media (min-width:721px) {#profile-hero .cc-mobile-media-loading{display:none!important;}}

/* Cine Connect v36: only header brand icon. Keep navigation and hero unchanged. */
.logo.cc-brand-header{display:inline-flex;align-items:center;gap:10px;text-decoration:none;min-width:0}
.cc-brand-header-icon{display:block;flex:0 0 auto;width:38px;height:38px;object-fit:contain;border-radius:50%}
.cc-brand-header-text{display:block;line-height:1.05;white-space:nowrap}
.cc-brand-header-text small{margin-top:4px;line-height:1.15}
@media(max-width:720px){.logo.cc-brand-header{gap:7px}.cc-brand-header-icon{width:30px;height:30px}}
</style><style id="cc-profile-media-visual-r1">
/* Keep the existing 16:9 stage; give the iframe a definite full-size parent. */
#showreel-player:has(.cc-reel-slides){position:relative;display:block;min-height:0;}
#showreel-player .cc-reel-slides{position:absolute;inset:0;display:flex;overflow-x:auto;overflow-y:hidden;scroll-snap-type:x mandatory;scrollbar-width:none;}
#showreel-player .cc-reel-slides::-webkit-scrollbar{display:none;}
#showreel-player .cc-reel-slide{flex:0 0 100%;min-width:0;height:100%;scroll-snap-align:start;overflow:hidden;}
#showreel-player .cc-reel-slide iframe{display:block;width:100%;height:100%;border:0;border-radius:0;}
#showreel-player .cc-reel-instagram{overflow-y:auto;}
#showreel-player .cc-reel-instagram iframe{min-height:420px;}
.cc-reel-nav{display:flex;flex-wrap:wrap;gap:6px;margin-top:10px;}
#filmography .cc-film-card .cc-provider-thumb{position:absolute;inset:0;width:100%;height:100%;aspect-ratio:auto;object-fit:cover;opacity:1;background:transparent;z-index:0;}
#filmography .cc-film-card:has(.cc-provider-thumb)::after{content:'';position:absolute;inset:0;background:linear-gradient(transparent 48%,rgba(12,7,20,.94) 100%);pointer-events:none;z-index:0;}
#filmography .cc-film-card .play-film{top:45%;z-index:2;}
</style>
<style id="cc-profile-layout-r2">
/* Match the existing .panel heading accent on the three full-width sections. */
.cc-r2-layout #filmography .cc-panel-top h2::before,
.cc-r2-layout #looks > h2::before,
.cc-r2-layout #awards > h2::before{content:"";display:inline-block;width:4px;height:21px;background:#c23aff;border-radius:3px;margin-right:10px;vertical-align:-3px;}

.cc-r2-layout{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:16px;align-items:stretch;--about-h:200px;--feature-h:420px;--info-h:300px;--gallery-h:300px;--film-h:340px;--extra-h:220px}
.cc-r2-layout>section{box-sizing:border-box;min-width:0;min-height:0;max-width:100%;margin:0;display:flex;flex-direction:column;overflow:hidden;padding:18px;border-radius:15px;overflow-wrap:anywhere;scroll-margin-top:135px}
.cc-r2-layout>section>h2,.cc-r2-layout .cc-panel-top{flex:0 0 auto;margin:0 0 12px;min-width:0;line-height:1.25}
.cc-r2-layout .cc-r2-scroll{flex:1 1 0;min-height:0;min-width:0;overflow:auto;overscroll-behavior:contain;scrollbar-width:thin;padding:0 5px 3px 0}
.cc-r2-layout .cc-r2-scroll:focus-visible,.cc-r2-layout .cc-filmstrip:focus-visible{outline:2px solid #bc74e8;outline-offset:-2px}
.cc-r2-layout #about{grid-column:1/-1;height:var(--about-h)}
.cc-r2-layout #about p{margin:0 0 9px}
.cc-r2-layout .cc-about-fields{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:10px}
.cc-r2-layout .cc-about-fields .kv{display:flex;flex-direction:column;align-items:flex-start;gap:5px;padding:8px 0}
.cc-r2-layout .kv{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:12px;align-items:start;padding:9px 0}
.cc-r2-layout .kv strong{min-width:0;text-align:right;white-space:normal;overflow-wrap:anywhere}
.cc-r2-layout .cc-about-fields .kv strong{text-align:left}
.cc-r2-layout #showreel{grid-column:span 2;height:var(--feature-h);display:flex;flex-direction:column;gap:10px;align-items:stretch;justify-content:start;padding:16px}
.cc-r2-layout #showreel:after{display:none}
.cc-r2-layout #showreel .reel-editorial{order:2;min-height:74px;max-height:96px;overflow:auto;display:flex;flex-wrap:wrap;align-items:center;gap:6px 12px;padding:0 2px;flex:0 0 84px}
.cc-r2-layout #showreel .reel-editorial h2{font-size:20px;line-height:1.15;margin:0}
.cc-r2-layout #showreel .reel-editorial h2 em{display:inline}
.cc-r2-layout #showreel .reel-kicker{font-size:10px;letter-spacing:.8px;flex-basis:100%}
.cc-r2-layout #showreel .reel-editorial p{display:block;font-size:11px;line-height:1.3;margin:0;max-width:none;flex:1 1 180px}
.cc-r2-layout #showreel .reel-editorial .btn{margin:0;font-size:11px;padding:7px 10px}
.cc-r2-layout #showreel .cc-reel-nav{margin:0}
.cc-r2-layout #showreel #showreel-player{order:1;flex:1 1 0;height:auto;min-height:200px;max-width:none;width:100%;aspect-ratio:auto;align-self:stretch;justify-self:stretch}
.cc-r2-layout #showreel-player .notice{display:grid;place-items:center;text-align:center;padding:12px}
.cc-r2-layout #attributes{height:var(--feature-h)}
.cc-r2-layout #skills,.cc-r2-layout #availability,.cc-r2-layout #connect{height:var(--info-h)}
.cc-r2-layout .chips{display:flex;flex-wrap:wrap;gap:6px;min-width:0}
.cc-r2-layout .chip{max-width:100%;white-space:normal;overflow-wrap:anywhere}
.cc-r2-layout .cc-contact-grid{display:grid;grid-template-columns:minmax(0,1fr);gap:0;padding:10px}
.cc-r2-layout .cc-contact-item{border-right:0;border-bottom:1px solid #654076;padding:8px 4px;min-width:0}
.cc-r2-layout .cc-contact-item:last-child{border-bottom:0}
.cc-r2-layout .cc-contact-item>div{min-width:0}
.cc-r2-layout .socials{display:flex;flex-wrap:wrap;gap:8px}
.cc-r2-layout #gallery{grid-column:1/-1;height:var(--gallery-h)}
.cc-r2-layout #gallery .cc-gallery-window{flex:1 1 0;min-height:0;overflow-x:auto;overflow-y:hidden}
.cc-r2-layout #gallery .cc-gallery-grid{display:flex;gap:12px;min-height:0;height:100%;align-items:stretch}
.cc-r2-layout #gallery .media-item{flex:0 0 148px;height:100%;min-height:0;max-height:none;min-width:0;aspect-ratio:auto}
.cc-r2-layout #gallery .media-item img{width:100%;height:100%;object-fit:contain}
.cc-r2-layout #gallery .empty,.cc-r2-layout #filmography .empty{flex:1;display:grid;place-items:center;text-align:center}
.cc-r2-layout #filmography{grid-column:1/-1;height:var(--film-h)}
.cc-r2-layout #filmography .cc-filmstrip{display:flex;gap:14px;overflow-x:auto;overflow-y:hidden;flex:1 1 0;min-height:0;align-items:stretch;padding:0 0 6px;scroll-snap-type:x proximity}
.cc-r2-layout #filmography .cc-film-card{flex:0 0 180px;height:100%;min-height:0;max-height:none;aspect-ratio:auto;padding:0;justify-content:flex-end;scroll-snap-align:start;text-align:left}
.cc-r2-layout #filmography .cc-film-card .film-thumb{inset:0 0 72px;width:100%;height:calc(100% - 72px);object-fit:cover}
.cc-r2-layout #filmography .cc-film-card:after{display:none}
.cc-r2-layout #filmography .cc-film-caption{position:relative;z-index:1;flex:0 0 72px;min-height:0;width:100%;overflow:auto;padding:9px;background:#140d20;border-top:1px solid #4d325c;scrollbar-width:thin}
.cc-r2-layout #filmography .cc-film-caption strong,.cc-r2-layout #filmography .cc-film-caption small{display:block;white-space:normal;overflow-wrap:anywhere}
.cc-r2-layout #filmography .cc-film-card time{z-index:3}
.cc-r2-layout #filmography .cc-no-video{position:absolute;inset:30px 10px 72px;display:grid;place-items:center;text-align:center;color:#e0cce8;font-size:12px;line-height:1.4}
.cc-r2-layout #looks{grid-column:span 2;height:var(--extra-h)}
.cc-r2-layout #awards{height:var(--extra-h)}
.cc-r2-layout .cc-looks-grid{min-width:0;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}
.cc-r2-layout .cc-look-col{min-width:0;padding:0;border:0}
@media(max-width:1050px){.cc-r2-layout{grid-template-columns:repeat(2,minmax(0,1fr));--about-h:220px;--feature-h:400px}.cc-r2-layout #showreel{grid-column:1/-1}.cc-r2-layout #attributes,.cc-r2-layout #skills,.cc-r2-layout #availability,.cc-r2-layout #connect{height:var(--info-h)}.cc-r2-layout #looks{grid-column:span 1}}
@media(max-width:650px){.cc-r2-layout{grid-template-columns:minmax(0,1fr);gap:12px;--about-h:260px;--feature-h:365px;--info-h:285px;--gallery-h:260px;--film-h:310px;--extra-h:200px}.cc-r2-layout>section{grid-column:1/-1!important;padding:14px}.cc-r2-layout .cc-about-fields{grid-template-columns:repeat(2,minmax(0,1fr));gap:6px 12px}.cc-r2-layout #showreel{padding:12px}.cc-r2-layout #gallery .media-item{flex-basis:125px}.cc-r2-layout #filmography .cc-film-card{flex-basis:155px}.cc-r2-layout .cc-panel-top{gap:8px}.cc-r2-layout .cc-panel-top h2{font-size:18px}.cc-r2-layout .cc-small-link{font-size:10px}}
</style>
<style id="cc-profile-layout-r23">
/* R2.3: all informational panels use page scrolling, never nested scrolling. */
.cc-r2-layout #about{--cc-panel-h:var(--about-h)}
.cc-r2-layout #attributes{--cc-panel-h:var(--feature-h)}
.cc-r2-layout :is(#skills,#availability,#connect){--cc-panel-h:var(--info-h)}
.cc-r2-layout :is(#looks,#awards){--cc-panel-h:var(--extra-h)}
@media(max-width:1050px){.cc-r2-layout #attributes{--cc-panel-h:var(--info-h)}}
.cc-r2-layout .cc-r2-scroll{overflow:clip;overscroll-behavior:auto;touch-action:pan-y;scrollbar-width:none;padding-right:0}
.cc-r2-layout>section:has(.cc-r22-content):is(:not(.cc-r22-ready),.cc-r22-expanded){height:auto;min-height:var(--cc-panel-h);align-self:start}
.cc-r2-layout>section:has(.cc-r22-content):is(:not(.cc-r22-ready),.cc-r22-expanded) .cc-r22-content{flex:0 0 auto;overflow:visible}
.cc-r22-inner{display:flow-root;min-width:0}
.cc-r22-toggle{flex:0 0 auto;align-self:flex-start;margin:6px 0 0;padding:6px 12px;border:1px solid #8151a1;border-radius:8px;background:#21142d;color:#e9c9ff;font:inherit;font-size:12px;cursor:pointer;min-height:32px;touch-action:manipulation}
.cc-r22-toggle[hidden]{display:none!important}
.cc-r22-toggle:focus-visible{outline:2px solid #d6a1ff;outline-offset:2px}
/* Keep deliberate horizontal carousels, with no visible scrollbar and no vertical scroll trapping. */
.tabs,.quick,.cc-r2-layout .cc-filmstrip,.cc-r2-layout .cc-gallery-window,#showreel-player .cc-reel-slides{scrollbar-width:none;overscroll-behavior:auto}
.tabs::-webkit-scrollbar,.quick::-webkit-scrollbar,.cc-r2-layout .cc-filmstrip::-webkit-scrollbar,.cc-r2-layout .cc-gallery-window::-webkit-scrollbar,#showreel-player .cc-reel-slides::-webkit-scrollbar{display:none}
.cc-r2-layout #showreel .reel-editorial{flex:0 0 auto;min-height:74px;max-height:none;overflow:visible}
.cc-r2-layout #showreel{height:auto;min-height:var(--feature-h)}
.cc-r2-layout #showreel #showreel-player{flex:1 0 max(200px,calc(var(--feature-h) - 132px))}
#showreel-player .cc-reel-instagram{overflow:clip}
#showreel-player .cc-reel-instagram iframe{min-height:0}
.cc-r2-layout #showreel:has(.cc-reel-instagram) #showreel-player{min-height:420px}
/* Captions grow to fit complete titles/roles, not into independent scroll areas. */
.cc-r2-layout #filmography{height:calc(var(--film-h) + var(--cc-caption-extra,0px))}
.cc-r2-layout #filmography .cc-film-caption{flex:0 0 calc(72px + var(--cc-caption-extra,0px));overflow:clip;scrollbar-width:none}
.cc-r2-layout #filmography .cc-film-card .film-thumb{bottom:calc(72px + var(--cc-caption-extra,0px));height:calc(100% - 72px - var(--cc-caption-extra,0px))}
.cc-r2-layout #filmography .cc-no-video{bottom:calc(72px + var(--cc-caption-extra,0px))}
</style>
<style id="cc-hero-alignment-r24">
/* Follow the exact cover boundary rather than a fixed skew angle. */
@media (min-width:721px){
 .hero-angle{inset:0!important;width:auto!important;height:auto!important;transform:none!important;box-shadow:none!important;pointer-events:none;clip-path:polygon(calc(62% - 3px) 0,62% 0,47% 100%,calc(47% - 3px) 100%);background:linear-gradient(180deg,#db83ff,#b848f5 55%,#e79bff)!important;opacity:1!important;}
}
@media (min-width:901px){
 .hero-angle{clip-path:polygon(calc(57% - 3px) 0,57% 0,47% 100%,calc(47% - 3px) 100%);}
}
</style>
<style id="cc-dynamic-chip-colors-r1">
/* Color-only enhancement: retain all existing chip geometry and wrapping. */
#skills .chip, #availability .chip, #looks .chip {
  background: linear-gradient(125deg, #51247c 0%, #70328d 55%, #8b346e 100%);
  border-color: #b16ad2;
  color: #fff5ff;
  box-shadow: inset 0 1px 0 rgba(255,255,255,.10);
}
</style>
<style id="cc-looks-layout-r25">
/* Fixed collapsed grid; only explicit expansion grows the page. */
.cc-r2-layout #looks{--cc-panel-h:380px;height:var(--cc-panel-h);gap:0;}
.cc-r2-layout #awards{--cc-panel-h:380px;height:var(--cc-panel-h)}
.cc-r2-layout #looks .cc-r22-content{overflow:clip;overscroll-behavior:auto;touch-action:pan-y;padding:0;scrollbar-width:none;flex:1 1 0;min-height:0}
.cc-r2-layout #looks .cc-r22-inner{height:100%;min-height:0}
.cc-r2-layout #looks .cc-looks-grid{height:100%;margin:0;display:grid;grid-template-columns:repeat(2,minmax(0,1fr));grid-template-rows:repeat(2,minmax(0,1fr));gap:10px}
.cc-r2-layout #looks .cc-look-col{min-width:0;min-height:0;padding:10px 12px;border:1px solid #8350a2;border-radius:11px;background:linear-gradient(145deg,#3b2051,#23162f);display:flex;flex-direction:column;overflow:clip;touch-action:pan-y}
.cc-r2-layout #looks .cc-look-col h3{flex:0 0 auto;margin:0 0 8px;padding:0 0 7px;border-bottom:1px solid #ae68d655;color:#f5cbff;font-size:12px;letter-spacing:.9px;line-height:1.3;overflow-wrap:anywhere}
.cc-r2-layout #looks .cc-look-col .chips{flex:0 0 auto;align-content:flex-start;gap:5px}
.cc-r2-layout #looks .cc-look-col .chip{background:linear-gradient(125deg,#51247c,#70328d 55%,#8b346e);border-color:#b16ad2;color:#fff5ff;box-shadow:inset 0 1px 0 #ffffff1a}
.cc-r2-layout #looks .cc-look-col .fine{margin:0;color:#d3b9df}
.cc-r2-layout #looks .cc-looks-actions{flex:0 0 38px;display:flex;align-items:flex-end;min-width:0}
.cc-r2-layout #looks .cc-r22-toggle{margin:0;min-height:32px}
.cc-r2-layout #looks:not(.cc-r22-ready),.cc-r2-layout #looks.cc-r22-expanded{height:auto;min-height:var(--cc-panel-h);align-self:start}
.cc-r2-layout #looks:is(:not(.cc-r22-ready),.cc-r22-expanded) .cc-r22-content{flex:0 0 auto;overflow:visible}
.cc-r2-layout #looks:is(:not(.cc-r22-ready),.cc-r22-expanded) .cc-r22-inner{height:auto}
.cc-r2-layout #looks:is(:not(.cc-r22-ready),.cc-r22-expanded) .cc-looks-grid{height:auto;grid-template-rows:none;grid-auto-rows:minmax(126px,auto)}
.cc-r2-layout #looks:is(:not(.cc-r22-ready),.cc-r22-expanded) .cc-look-col{overflow:visible}
/* At tablet widths use the full row for readable group widths. */
@media(max-width:1050px) and (min-width:651px){.cc-r2-layout #looks{grid-column:1/-1}.cc-r2-layout #awards{--cc-panel-h:220px;height:var(--cc-panel-h);grid-column:1/-1}}
@media(max-width:650px){.cc-r2-layout #looks{--cc-panel-h:610px}.cc-r2-layout #looks .cc-looks-grid{grid-template-columns:minmax(0,1fr);grid-template-rows:repeat(4,minmax(0,1fr))}.cc-r2-layout #looks:is(:not(.cc-r22-ready),.cc-r22-expanded) .cc-looks-grid{grid-template-rows:none;grid-auto-rows:minmax(126px,auto)}.cc-r2-layout #awards{--cc-panel-h:200px;height:var(--cc-panel-h)}}
</style>
<style id="cc-skills-layout-r26">
/* Fixed collapsed grid; only explicit expansion grows the page. */
.cc-r2-layout #skills{--cc-panel-h:440px;height:var(--cc-panel-h);gap:0;}
@media(min-width:651px){.cc-r2-layout :is(#availability,#connect){--cc-panel-h:440px;height:var(--cc-panel-h)}}
.cc-r2-layout #skills .cc-r22-content{overflow:clip;overscroll-behavior:auto;touch-action:pan-y;padding:0;scrollbar-width:none;flex:1 1 0;min-height:0}
.cc-r2-layout #skills .cc-r22-inner{height:100%;min-height:0}
.cc-r2-layout #skills .cc-skills-grid{height:100%;margin:0;display:grid;grid-template-columns:minmax(0,1fr);grid-template-rows:repeat(3,minmax(0,1fr));gap:10px}
.cc-r2-layout #skills .cc-skill-col{min-width:0;min-height:0;padding:10px 12px;border:1px solid #8350a2;border-radius:11px;background:linear-gradient(145deg,#3b2051,#23162f);display:flex;flex-direction:column;overflow:clip;touch-action:pan-y}
.cc-r2-layout #skills .cc-skill-col h3{flex:0 0 auto;margin:0 0 8px;padding:0 0 7px;border-bottom:1px solid #ae68d655;color:#f5cbff;font-size:12px;letter-spacing:.9px;line-height:1.3;overflow-wrap:anywhere}
.cc-r2-layout #skills .cc-skill-col .chips{flex:0 0 auto;align-content:flex-start;gap:5px}
.cc-r2-layout #skills .cc-skill-col .chip{background:linear-gradient(125deg,#51247c,#70328d 55%,#8b346e);border-color:#b16ad2;color:#fff5ff;box-shadow:inset 0 1px 0 #ffffff1a}
.cc-r2-layout #skills .cc-skill-col .fine{margin:0;color:#d3b9df}
.cc-r2-layout #skills .cc-skills-actions{flex:0 0 38px;display:flex;align-items:flex-end;min-width:0}
.cc-r2-layout #skills .cc-r22-toggle{margin:0;min-height:32px}
.cc-r2-layout #skills:not(.cc-r22-ready),.cc-r2-layout #skills.cc-r22-expanded{height:auto;min-height:var(--cc-panel-h);align-self:start}
.cc-r2-layout #skills:is(:not(.cc-r22-ready),.cc-r22-expanded) .cc-r22-content{flex:0 0 auto;overflow:visible}
.cc-r2-layout #skills:is(:not(.cc-r22-ready),.cc-r22-expanded) .cc-r22-inner{height:auto}
.cc-r2-layout #skills:is(:not(.cc-r22-ready),.cc-r22-expanded) .cc-skills-grid{height:auto;grid-template-rows:none;grid-auto-rows:minmax(126px,auto)}
.cc-r2-layout #skills:is(:not(.cc-r22-ready),.cc-r22-expanded) .cc-skill-col{overflow:visible}

.cc-r2-layout #skills{overflow:clip;touch-action:pan-y}
.cc-r2-layout #skills .cc-skill-col h3{text-transform:uppercase}
.cc-r2-layout #skills .cc-r22-content::-webkit-scrollbar,.cc-r2-layout #skills .cc-skill-col::-webkit-scrollbar{display:none}
</style>
<style id="cc-physical-icons-r1">
#attributes .cc-physical-label{display:flex;align-items:center;gap:8px;min-width:0;overflow-wrap:anywhere}
#attributes .cc-physical-label svg{width:16px;height:16px;flex:0 0 16px;color:#ce8af5}
</style>
<style id="cc-preferred-contact-icons">
#connect .cc-preferred-contact-icon{display:inline-flex;align-items:center;justify-content:center;width:20px;height:20px;flex:0 0 20px;color:#d37bff}
#connect .cc-preferred-contact-icon svg{display:block;width:20px;height:20px}
</style>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Share+Tech+Mono&amp;display=swap">

</head><body>
<header class="top"><div class="wrap top-inner"><a class="logo cc-brand-header" href="https://www.cineconnect.cc/"><img class="cc-brand-header-icon" src="/p/favicon-192.png" alt="" aria-hidden="true" width="38" height="38"><span class="cc-brand-header-text">CINE <b>CONNECT</b><small>THE CINEMA ECOSYSTEM</small></span></a><nav class="nav"><a href="https://www.cineconnect.cc/crafts">Explore Crafts</a><a href="https://www.cineconnect.cc/opportunities">Opportunities</a><a href="https://www.cineconnect.cc/learning">Learning Hub</a><a href="https://www.cineconnect.cc/magazine">Magazine</a></nav><a class="btn primary" href="https://www.cineconnect.cc/">Join Cine Connect</a></div></header>
<?php if(!$p):?><main class="notfound"><h1>Profile not available</h1><p>This profile is unpublished, removed, or temporarily unreachable.</p><a class="btn primary" href="https://www.cineconnect.cc/">Home</a></main>
<?php else:?>

<section class="hero" id="profile-hero">
  <div class="cc-mobile-media-loading" id="cc-mobile-media-loading" role="status" aria-live="polite" data-cover-url="<?php if(!empty($m['cover_photo'])):?><?=e(mediaLink($id,'cover'))?><?php endif;?>" aria-label="Loading profile media">
  <span class="cc-mobile-loading-spinner" aria-hidden="true"></span>
  <span class="cc-mobile-loading-label">Loading profile…</span>
  <span class="cc-mobile-loading-sub">Preparing your Cine Connect profile</span>
</div>
  <!-- Mobile only: dedicated strip for this user's published cover photo. Desktop retains its original hero. -->
  <div class="cc-mobile-cover" <?php if(!empty($m['cover_photo'])):?>style="--cc-mobile-cover:url('<?=e(mediaLink($id,'cover'))?>')"<?php endif;?> role="img" aria-label="<?=e($name)?> cover photo"></div>
  <div class="hero-stage" <?php if(!empty($m['cover_photo'])):?>style="--cc-hero-image:url('<?=e(mediaLink($id,'cover'))?>')"<?php endif;?>></div><div class="hero-angle" aria-hidden="true"></div>
  <div class="wrap hero-layout">
    <div class="cc-mobile-identity"><div class="eyebrow cc-craft-heading"><span class="cc-craft-primary"><?=e($primaryCraftHeading)?></span><?php if($secondaryCraftHeadings):?><span class="cc-craft-secondary"> - <?=e(implode(" - ",$secondaryCraftHeadings))?></span><?php endif;?></div><h1><?=e($name)?> <?php if(!empty($p['verified'])):?><span class="verified" aria-label="Verified professional">✦</span><?php endif;?></h1></div>
    <div class="portrait"><?php if(!empty($m['profile_photo'])):?><img src="<?=e(mediaLink($id,'photo'))?>" alt="<?=e($name)?> profile photo" loading="eager"><?php else:?><?=e(strtoupper(substr($name,0,1)))?><?php endif;?></div>
    <div class="hero-info"><div class="eyebrow cc-craft-heading"><span class="cc-craft-primary"><?=e($primaryCraftHeading)?></span><?php if($secondaryCraftHeadings):?><span class="cc-craft-secondary"> - <?=e(implode(" - ",$secondaryCraftHeadings))?></span><?php endif;?></div>
      <h1><?=e($name)?> <?php if(!empty($p['verified'])):?><span class="verified" aria-label="Verified professional" title="Verified professional">✦</span><?php endif;?></h1>
      <p class="meta"><?=e($primary)?><?php if($loc):?> · <?=e($loc)?><?php endif;?></p>
<div class="cc-mobile-details" aria-label="Professional profile details">
<div class="cc-mobile-detail"><span class="cc-mobile-detail-icon" aria-hidden="true"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="8" cy="8" r="3"/><circle cx="16.5" cy="8.5" r="2.5"/><path d="M2.5 20v-2c0-3 2.3-5 5.5-5s5.5 2 5.5 5v2M14 14c3.5 0 6 2 6 5v1"/></svg></span><span>Industry Age in Years: <?=e(ccNA(val($p,'industry_age_years')))?></span></div>
<div class="cc-mobile-detail"><span class="cc-mobile-detail-icon" aria-hidden="true"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M20 10c0 6-8 12-8 12S4 16 4 10a8 8 0 1 1 16 0Z"/><circle cx="12" cy="10" r="2.6"/></svg></span><span><?=e(ccNA($loc))?></span></div>
<div class="cc-mobile-detail"><span class="cc-mobile-detail-icon" aria-hidden="true"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c-3 3-4 6-4 9s1 6 4 9M12 3c3 3 4 6 4 9s-1 6-4 9"/></svg></span><span><?=e(ccNA(implode(' · ',$lang)))?></span></div>
<div class="cc-mobile-detail"><span class="cc-mobile-detail-icon" aria-hidden="true"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="5" width="18" height="16" rx="2"/><path d="M7 3v5m10-5v5M3 10h18M8 14h3m3 0h2M8 18h3"/></svg></span><span>DOB: <?php if(!empty($p['date_of_birth_public']) && val($p,'date_of_birth')): $dob=strtotime(val($p,'date_of_birth')); echo $dob!==false?e(date('d - m - Y',$dob)):'Not available'; else:?>Private<?php endif;?></span></div>
<div class="cc-mobile-detail"><span class="cc-mobile-detail-icon" aria-hidden="true"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="2" y="5" width="20" height="15" rx="2"/><circle cx="8" cy="11" r="2"/><path d="M5.5 17c0-2 5-2 5 0m3-7h5m-5 4h5m-5 3h3"/></svg></span><span>Union Card No: <?=e(ccNA(val($p,'union_card')))?></span></div>

</div>
      <div class="actions"><button class="btn" id="share">↗ Share Profile</button></div>
      <div class="cc-stats-strip hero-statistics"><div class="quick cc-stats" aria-label="Professional highlights">
        <?php foreach([['n'=>count($credits),'label'=>'Credits','target'=>'#filmography','icon'=>'▣'],['n'=>count($gallery),'label'=>'Gallery Photos','target'=>'#gallery','icon'=>'▧'],['n'=>count($awards),'label'=>'Listed Awards','target'=>'#awards','icon'=>'♜'],['n'=>count($lang),'label'=>'Languages','target'=>'#about','icon'=>'文']] as $stat):?>
          <a class="cc-stat" href="<?=e($stat['target'])?>"><span class="cc-stat-iconbox" aria-hidden="true"><span class="cc-stat-desktop-icon"><?=e($stat['icon'])?></span><span class="cc-stat-mobile-icon"><?php if($stat['label']==='Credits'):?><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="9" width="18" height="12" rx="2"/><path d="M3 9l-1-4 17-3 2 5-18 2ZM7 4l3 4M14 3l3 4M8 13l5 3-5 3v-6Z"/></svg><?php elseif($stat['label']==='Gallery Photos'):?><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="6" width="17" height="15" rx="2"/><path d="M7 3h14v14M5 17l5-5 4 4 2-2 4 4M8 10h.01"/></svg><?php elseif($stat['label']==='Listed Awards'):?><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M7 3h10v6a5 5 0 0 1-10 0V3ZM7 5H3v3a4 4 0 0 0 5 4M17 5h4v3a4 4 0 0 1-5 4M12 14v4m-4 3h8m-7-3h6v3H9z"/></svg><?php endif;?></span></span><span class="cc-stat-copy"><strong><?=e($stat['n'])?></strong><small><span class="cc-stat-label-desktop"><?=e($stat['label'])?></span><span class="cc-stat-label-mobile"><?=e($stat['label']==='Gallery Photos'?'Photos':($stat['label']==='Listed Awards'?'Awards':$stat['label']))?></span></small></span></a>
        <?php endforeach; ?>
      </div></div>
    </div>
  </div>
</section>
<div class="wrap"><nav class="tabs" aria-label="Profile sections"><a href="#about">About Me</a><a href="#gallery">Gallery</a><a href="#filmography">Filmography</a><a href="#attributes">Physical Attributes</a><a href="#skills">Skills &amp; Accents</a><a href="#looks">Looks &amp; Screen Presence</a><a href="#availability">Availability</a><a href="#awards">Awards</a><a href="#connect">Connect</a></nav>
<div class="cc-main-layout cc-r2-layout">
<section class="panel" id="about"><h2>About Me</h2><div class="cc-r2-scroll cc-r22-content" id="cc-about-content" role="region" aria-label="About Me"><div class="cc-r22-inner"><p><?=e(ccNA(val($p,'biography')))?></p><hr class="cc-about-divider"><div class="cc-about-fields"><div class="kv"><span>Primary Craft</span><strong><?=e($craftKey!==''?ccNA($primaryCraftHeading):'N/A')?></strong></div><div class="kv"><span>Secondary Craft(s)</span><strong><?=e(ccNA(implode(' - ',$secondaryCraftHeadings)))?></strong></div><div class="kv"><span>Location</span><strong><?=e(ccNA($loc))?></strong></div><div class="kv"><span>Languages</span><strong><?=e(ccNA(implode(', ',$lang)))?></strong></div></div><h3 class="subheading">Training</h3><p><?=e(ccNA($m['training']??null))?></p></div></div><button type="button" class="cc-r22-toggle" aria-controls="cc-about-content" aria-expanded="false" data-more="Read More" data-less="Read Less" hidden>Read More</button></section>
<section class="showreel-feature" id="showreel" aria-labelledby="showreel-heading">
  <div class="reel-editorial"><div class="reel-kicker">◉ FEATURED SHOWREEL</div><h2 id="showreel-heading">Watch My <em>Showreel</em></h2><p>Discover published performances and screen presence through Cine Connect.</p><?php if($ccIsDev&&count($reels)>1):?><div class="cc-reel-nav" aria-label="Choose showreel"><?php foreach($reels as $i=>$r):?><button type="button" class="btn" data-cc-reel-index="<?=$i?>" aria-label="Showreel <?=($i+1)?>"><?=($i+1)?></button><?php endforeach;?></div><?php endif;?></div>
  <div class="reel-stage" id="showreel-player"><?php if($ccIsDev && $reels):?><div class="cc-reel-slides"><?php foreach($reels as $i=>$r):$embed=ccEmbed($r['embed']??'');$thumb=ccProjectThumbnail($r);$portrait=ccShowreelPortrait($r);?><div class="cc-reel-slide"><button type="button" class="cc-showreel-launch" data-reel-embed="<?=e($embed)?>" data-reel-ratio="<?=$portrait?'portrait':'landscape'?>" aria-label="Open <?=e(val($r,'title','Showreel'))?> in video popup"><?php if($thumb!==''):?><img class="cc-provider-thumb" src="<?=e($thumb)?>" alt="" loading="lazy" referrerpolicy="no-referrer"><?php endif;?><span class="cc-showreel-play" aria-hidden="true">▶</span><span class="cc-showreel-caption"><?=e(val($r,'title','Showreel'))?></span></button></div><?php endforeach;?></div><?php elseif($reels):$r=$reels[0];?><button type="button" class="cc-showreel-launch" data-reel-mp4="<?=e(mediaLink($id,'showreel',val($r,'id')))?>" data-reel-hls="<?=e(mediaLink($id,'showreel_hls',val($r,'id')))?>" data-reel-ratio="landscape" aria-label="Open showreel in video popup"><span class="cc-showreel-play" aria-hidden="true">▶</span><span class="cc-showreel-caption"><?=e(val($r,'title','Showreel'))?></span></button><?php else:?><div class="notice">Showreel not available</div><?php endif;?></div>
</section>
<section class="panel" id="attributes"><h2>Physical Attributes</h2><div class="cc-r2-scroll cc-r22-content" id="cc-attributes-content" role="region" aria-label="Physical Attributes"><div class="cc-r22-inner"><?php $ccPhysicalIcons = ['gender'=>'<circle cx="9" cy="9" r="4"/><path d="M12 6l7-4m-5 0h5v5M9 13v8m-3-3h6"/>','height_cm'=>'<path d="M7 3h10v18H7zM7 7h4M7 11h6M7 15h4M7 19h6"/>','acting_age_range'=>'<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4m8-4v4M8 15h8"/>','eyes'=>'<path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>','hair'=>'<path d="M4 13V9a8 8 0 0 1 16 0v4M4 13c4 0 7-3 9-7 1 4 4 6 7 7M6 16c1 4 3 5 6 5s5-1 6-5"/>','body_type'=>'<circle cx="12" cy="4" r="2"/><path d="M4 8l8 2 8-2M12 10v6m0 0-4 6m4-6 4 6"/>']; ?><?php foreach(['Gender'=>'gender','Height (cm)'=>'height_cm','Industry Age (Years)'=>'acting_age_range','Eyes'=>'eyes','Hair'=>'hair','Body Type'=>'body_type'] as $label=>$key):?><div class="kv"><span class="cc-physical-label"><svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><?= $ccPhysicalIcons[$key] ?></svg><?=e($label)?></span><strong><?=e(ccNA($physical[$key]??null))?></strong></div><?php endforeach;?></div></div><button type="button" class="cc-r22-toggle" aria-controls="cc-attributes-content" aria-expanded="false" data-more="Show More" data-less="Show Less" hidden>Show More</button></section>
<section class="panel" id="skills"><h2>Skills &amp; Accents</h2><div class="cc-r2-scroll cc-r22-content" id="cc-skills-content" role="region" aria-label="Skills &amp; Accents"><div class="cc-r22-inner"><div class="cc-skills-grid"><?php foreach(['Skills'=>$skills,'Accents'=>$accents,'Talents'=>$talents] as $label=>$values):?><div class="cc-skill-col"><h3><?=e($label)?></h3><?php if($values):?><div class="chips"><?php foreach($values as $x):?><span class="chip"><?=e($x)?></span><?php endforeach;?></div><?php else:?><p class="fine">N/A</p><?php endif;?></div><?php endforeach;?></div></div></div><div class="cc-skills-actions"><button type="button" class="cc-r22-toggle" aria-controls="cc-skills-content" aria-expanded="false" data-more="Show More" data-less="Show Less" hidden>Show More</button></div></section>
<section class="panel" id="availability"><h2>Availability</h2><div class="cc-r2-scroll cc-r22-content" id="cc-availability-content" role="region" aria-label="Availability"><div class="cc-r22-inner"><div class="kv"><span>Status</span><strong><?=e(ccNA(val($p,'availability')))?></strong></div><div class="kv"><span>Collaboration</span><strong><?=isset($p['collaborate'])?(!empty($p['collaborate'])?'Open':'Not open'):'N/A'?></strong></div><h3 class="subheading">Open To</h3><div class="chips"><?php foreach((lst($p['open_to']??[])?:['N/A']) as $x):?><span class="chip"><?=e($x)?></span><?php endforeach;?></div></div></div><button type="button" class="cc-r22-toggle" aria-controls="cc-availability-content" aria-expanded="false" data-more="Show More" data-less="Show Less" hidden>Show More</button></section>
<section class="panel" id="connect"><h2>Professional Contact</h2><div class="cc-r2-scroll cc-r22-content" id="cc-connect-content" role="region" aria-label="Professional Contact"><div class="cc-r22-inner">
<div class="cc-contact-grid">
 <div class="cc-contact-item"><span aria-hidden="true">▣</span><div><small>Representative</small><strong><?=e(ccNA($rep))?></strong></div></div>
 <div class="cc-contact-item"><span class="cc-preferred-contact-icon" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><?= $ccContactIcon ?></svg></span><div><small>Preferred contact method</small><strong><?=e($preferredContact==='Not specified'?'N/A':$preferredContact)?></strong></div></div>
 <div class="cc-contact-item"><span aria-hidden="true">☎</span><div><small>Industry messages</small><strong><?=array_key_exists('industry_messages',$contact)&&$contact['industry_messages']!==null?($industryMessages?'Enabled':'Not enabled'):'N/A'?></strong></div></div>
</div>
<?php if(!empty($p['socials'])):?><div class="socials cc-contact-socials"><?php foreach(($p['socials']??[]) as $label=>$link):$safe=socialLink($link);if(!$safe)continue;?><a href="<?=e($safe)?>" target="_blank" rel="noopener noreferrer nofollow"><?=e(ucfirst((string)$label))?> ↗</a><?php endforeach;?></div><?php endif;?>
</div></div><button type="button" class="cc-r22-toggle" aria-controls="cc-connect-content" aria-expanded="false" data-more="Show More" data-less="Show Less" hidden>Show More</button></section>
<section class="panel" id="gallery" aria-label="Professional Gallery"><div class="cc-panel-top"><h2>Professional Gallery <small style="font:500 13px Inter,sans-serif;color:#d4a7ef">(<?=count($gallery)?>)</small></h2><?php if(count($gallery)>1):?><button type="button" class="cc-gallery-next" id="gallery-next" aria-label="Show next gallery photos" title="Next gallery photos">➜</button><?php endif;?></div><?php if($gallery):?><div class="cc-gallery-window" id="gallery-window" tabindex="0" aria-label="Gallery photographs, scroll horizontally"><div class="media-grid cc-gallery-grid"><?php foreach($gallery as $i=>$photo):$link=mediaLink($id,'gallery',val($photo,'id'));?><button class="media-item" data-image="<?=e($link)?>" aria-label="View photo <?=($i+1)?>"><img loading="lazy" src="<?=e($link)?>" alt="<?=e($name)?> portfolio photo <?=($i+1)?>"></button><?php endforeach;?></div></div><div class="cc-gallery-progress" aria-hidden="true"><span id="gallery-progress-indicator"></span></div><?php else:?><div class="empty">No portfolio photos available</div><?php endif;?></section>
<section class="cc-full-panel cc-wide-film" id="filmography"><div class="cc-panel-top"><h2>Filmography <small>(<?=count($credits)?>)</small></h2><a href="#filmography" class="cc-small-link">Published projects</a></div>
<?php if($credits):?><div class="cc-filmstrip" tabindex="0" aria-label="Published projects, scroll horizontally"><?php foreach($credits as $c):
$title=val($c,'title','Untitled project');$linked=null;
$creditId=val($c,'id');
if($creditId!==''){foreach($projects as $pr){if(val($pr,'id')===$creditId){$linked=$pr;break;}}}
if(!$linked){$matches=array_values(array_filter($projects,static fn($pr)=>strcasecmp(trim(val($pr,'title')),trim($title))===0));if(count($matches)===1||(!$ccIsDev&&count($matches)>0))$linked=$matches[0];}
$clipid=$linked?val($linked,'id'):'';
if($ccIsDev&&$clipid&&ccEmbed($linked['embed']??'')==='')$clipid='';
$projectThumb=$ccIsDev&&$clipid?ccProjectThumbnail($linked):'';
?>
<?php if($clipid && $ccIsDev):?><button class="cc-film-card video-available clip" type="button" data-reel-embed="<?=e(ccEmbed($linked['embed']??''))?>" data-reel-ratio="<?=ccShowreelPortrait($linked)?'portrait':'landscape'?>" data-player-title="<?=e($title)?>" aria-label="Play <?=e($title)?> project clip"><?php if($projectThumb!==''):?><img class="film-thumb cc-provider-thumb" loading="lazy" src="<?=e($projectThumb)?>" alt="" referrerpolicy="no-referrer"><?php endif;?><span class="play-film" aria-hidden="true">▶</span>
<?php elseif($clipid):?><button class="cc-film-card video-available clip" type="button" data-reel-mp4="<?=e(mediaLink($id,'project',$clipid))?>" data-reel-hls="<?=e(mediaLink($id,'project_hls',$clipid))?>" data-reel-ratio="landscape" data-player-title="<?=e($title)?>" aria-label="Play <?=e($title)?> project clip"><img class="film-thumb" loading="lazy" src="<?=e(mediaLink($id,'project_thumb',$clipid))?>" alt=""><span class="play-film" aria-hidden="true">▶</span>
<?php else:?><article class="cc-film-card"><span class="cc-no-video">Video not available</span><?php endif;?><div class="cc-film-caption"><strong><?=e(ccNA($title))?></strong><small><?=e(ccNA(val($c,'role',val($c,'type'))))?></small></div><time><?=e(ccNA(val($c,'year')))?></time><?php if($clipid):?></button><?php else:?></article><?php endif;?>
<?php endforeach;?></div><?php else:?><p class="empty">No projects available</p><?php endif;?>
</section>
<section class="cc-full-panel" id="looks"><h2>Looks &amp; Screen Presence</h2><div class="cc-r2-scroll cc-r22-content" id="cc-looks-content" role="region" aria-label="Looks &amp; Screen Presence"><div class="cc-r22-inner"><div class="cc-looks-grid"><?php foreach($looks as $label=>$values):?><div class="cc-look-col"><h3><?=e($label)?></h3><?php if($values):?><div class="chips"><?php foreach($values as $value):?><span class="chip"><?=e(ccLookDisplayLabel((string)$value))?></span><?php endforeach;?></div><?php else:?><p class="fine">N/A</p><?php endif;?></div><?php endforeach;?></div></div></div><div class="cc-looks-actions"><button type="button" class="cc-r22-toggle" aria-controls="cc-looks-content" aria-expanded="false" data-more="Show More" data-less="Show Less" hidden>Show More</button></div></section>
<section class="cc-full-panel cc-bottom-card" id="awards"><h2>Awards &amp; Recognition (<?=count($awards)?>)</h2><div class="cc-r2-scroll cc-r22-content" id="cc-awards-content" role="region" aria-label="Awards &amp; Recognition"><div class="cc-r22-inner"><?php if(!$awards):?><div class="empty">N/A</div><?php endif;?><?php foreach($awards as $a):?><div class="cc-award-line"><span class="trophy" aria-hidden="true">🏆</span><div><strong><?=e(val($a,'award'))?></strong><small><?=e(val($a,'title'))?><?=val($a,'year')?' · '.e(val($a,'year')):''?></small></div></div><?php endforeach;?></div></div><button type="button" class="cc-r22-toggle" aria-controls="cc-awards-content" aria-expanded="false" data-more="Show More" data-less="Show Less" hidden>Show More</button></section>
</div>
<section class="cta" id="casting"><div><div class="eyebrow">FOR PRODUCTION HOUSES &amp; CASTING AGENCIES</div><h2>Find the talent. Make the film.</h2><p>Explore verified portfolios, watch published Showreels, review real project experience and build your next production team with Cine Connect.</p><div class="chips"><span class="chip">✓ Verified Professionals</span><span class="chip">✓ Visual Portfolios</span><span class="chip">✓ Collaboration</span><span class="chip">✓ 24 Crafts</span></div></div><a class="btn gold" href="https://www.cineconnect.cc/">Join Cine Connect ↗</a></section></div>
<?php endif;?><footer class="footer">© Cine Connect · The Cinema Ecosystem</footer>

<style>
/* v38: gallery photo lightbox navigation only; normal gallery & video player unchanged */
#lightbox .cc-lightbox-arrow,#lightbox .cc-lightbox-count{display:none}
#lightbox.open.cc-lightbox-photo .cc-lightbox-arrow{display:flex;align-items:center;justify-content:center}
#lightbox.open.cc-lightbox-photo .cc-lightbox-count{display:block}
#lightbox .cc-lightbox-arrow{position:absolute;top:50%;transform:translateY(-50%);z-index:102;width:48px;height:56px;border-radius:14px;border:1px solid #ac62cc;background:#21102ddd;color:#fff;font-size:32px;line-height:1;box-shadow:0 4px 30px #0009;transition:background .15s}
#lightbox .cc-lightbox-arrow:hover{background:#6d2896}
#lightbox .cc-lightbox-arrow:focus-visible{outline:2px solid #eec6ff;outline-offset:3px}
#lightbox .cc-lightbox-prev{left:14px}
#lightbox .cc-lightbox-next{right:14px}
#lightbox .cc-lightbox-count{position:absolute;left:50%;bottom:14px;transform:translateX(-50%);border:1px solid #624271;background:#1e122ce8;padding:7px 15px;border-radius:30px;color:#f5eafa;font:600 13px Inter,system-ui,sans-serif;z-index:102}
#lightbox.cc-lightbox-photo #lightbox-content{display:flex;align-items:center;justify-content:center;max-width:100%;max-height:calc(100dvh - 110px);width:100%;height:100%}
#lightbox.cc-lightbox-photo #lightbox-content img{max-height:calc(100dvh - 110px);max-width:calc(100vw - 140px);width:auto;height:auto;object-fit:contain;user-select:none;-webkit-user-drag:none}
@media(max-width:720px){#lightbox{padding:12px 4px 54px}#lightbox .close{top:10px;right:10px;padding:4px 12px;border-radius:16px}#lightbox .cc-lightbox-arrow{width:42px;height:56px;font-size:28px;top:50%;background:#271235e6}#lightbox .cc-lightbox-prev{left:2px}#lightbox .cc-lightbox-next{right:2px}#lightbox .cc-lightbox-count{bottom:10px;padding:8px 16px;font-size:14px}#lightbox.cc-lightbox-photo #lightbox-content{max-height:calc(100dvh - 88px)}#lightbox.cc-lightbox-photo #lightbox-content img{max-width:calc(100vw - 16px);max-height:calc(100dvh - 88px)}}
</style>
<div class="lightbox" id="lightbox" role="dialog" aria-modal="true" aria-label="Media viewer"><button class="close" id="close" aria-label="Close media viewer">×</button><button type="button" class="cc-lightbox-arrow cc-lightbox-prev" id="cc-lightbox-prev" aria-label="Previous gallery photo" title="Previous photo">&#10094;</button><div id="lightbox-content"></div><button type="button" class="cc-lightbox-arrow cc-lightbox-next" id="cc-lightbox-next" aria-label="Next gallery photo" title="Next photo">&#10095;</button><div class="cc-lightbox-count" id="cc-lightbox-count" aria-live="polite"></div></div>
<script>
/* v33: wait only for critical hero images. Lazy gallery images/videos intentionally excluded. */
(function(){
  const overlay=document.getElementById('cc-mobile-media-loading');
  if(!overlay||!window.matchMedia('(max-width:720px)').matches)return;
  let finished=false;
  function finish(){if(finished)return;finished=true;overlay.classList.add('cc-ready');overlay.setAttribute('aria-hidden','true');}
  const portrait=document.querySelector('#profile-hero .portrait img');
  const coverUrl=overlay.getAttribute('data-cover-url')||'';
  const jobs=[];
  if(portrait){jobs.push(new Promise(resolve=>{
    if(portrait.complete){resolve();return;}
    portrait.addEventListener('load',resolve,{once:true});
    portrait.addEventListener('error',resolve,{once:true});
  }));}
  if(coverUrl){jobs.push(new Promise(resolve=>{
    const cover=new Image();
    cover.onload=resolve;cover.onerror=resolve;
    cover.src=coverUrl;
    if(cover.complete)resolve();
  }));}
  const watchdog=window.setTimeout(finish,15000);
  Promise.all(jobs).then(()=>{window.clearTimeout(watchdog);finish();}).catch(finish);
  if(!jobs.length){window.clearTimeout(watchdog);finish();}
})();
</script>
<script>
(()=>{const box=document.getElementById('lightbox'),target=document.getElementById('lightbox-content');function close(){if(!box)return;box.classList.remove('open');target.replaceChildren();document.body.style.overflow='';}document.getElementById('close')?.addEventListener('click',close);box?.addEventListener('click',e=>{if(e.target===box)close()});document.addEventListener('keydown',e=>{if(e.key==='Escape')close()});document.querySelectorAll('img').forEach(im=>{im.addEventListener('error',()=>{im.style.opacity='.22';im.setAttribute('title','Media not reachable from the website');});});document.querySelectorAll('[data-image]').forEach(el=>el.addEventListener('click',()=>{const i=document.createElement('img');i.src=el.dataset.image;i.alt='Expanded professional portfolio image';target.replaceChildren(i);box.classList.add('open');document.body.style.overflow='hidden'}));(()=>{const win=document.getElementById('gallery-window'),next=document.getElementById('gallery-next'),bar=document.getElementById('gallery-progress-indicator');if(!win)return;const update=()=>{if(!bar)return;const total=win.scrollWidth,visible=win.clientWidth,progress=total>visible?win.scrollLeft/(total-visible):0;const width=Math.min(100,Math.max(16,100*visible/Math.max(total,1)));bar.style.width=width+'%';bar.style.left=((100-width)*Math.min(1,Math.max(0,progress)))+'%';};next?.addEventListener('click',()=>{const end=win.scrollWidth-win.clientWidth;if(end<=2)return;if(win.scrollLeft>=end-8){win.scrollTo({left:0,behavior:'smooth'});}else{win.scrollBy({left:Math.max(win.clientWidth*.82,140),behavior:'smooth'});}});win.addEventListener('scroll',update,{passive:true});window.addEventListener('resize',update);update();})();document.querySelectorAll('[data-video]').forEach(el=>el.addEventListener('click',()=>{const v=document.createElement('video');v.controls=true;v.playsInline=true;v.className='modal-video';v.preload='none';target.replaceChildren(v);box.classList.add('open');document.body.style.overflow='hidden';window.CCVideoFast?.play(v,el.dataset.fastHls||'',el.dataset.video||'')}));const url=location.origin+location.pathname;document.getElementById('copy')?.addEventListener('click',async()=>{try{await navigator.clipboard.writeText(url);document.getElementById('copy').textContent='✓ Copied'}catch{prompt('Copy profile link',url)}});document.getElementById('share')?.addEventListener('click',async()=>{if(navigator.share){try{await navigator.share({title:document.title,url});return}catch(e){if(e.name==='AbortError')return}}try{await navigator.clipboard.writeText(url);alert('Profile link copied')}catch{prompt('Share profile link',url)}})})();
</script>
<script>
/* v38: preserves existing lightbox open/close and video behavior */
(()=>{
  const lightbox=document.getElementById('lightbox');
  const content=document.getElementById('lightbox-content');
  const previous=document.getElementById('cc-lightbox-prev');
  const next=document.getElementById('cc-lightbox-next');
  const counter=document.getElementById('cc-lightbox-count');
  if(!lightbox||!content||!previous||!next||!counter)return;
  const images=Array.from(document.querySelectorAll('#gallery [data-image]')).filter(el=>!!el.dataset.image);
  let active=-1;
  function show(index){
    if(images.length===0)return;
    active=(index+images.length)%images.length;
    const photo=document.createElement('img');
    photo.src=images[active].dataset.image;
    photo.alt='Professional portfolio photo '+(active+1)+' of '+images.length;
    photo.decoding='async';
    content.replaceChildren(photo);
    counter.textContent=(active+1)+' / '+images.length;
    lightbox.classList.add('cc-lightbox-photo');
  }
  images.forEach((item,index)=>item.addEventListener('click',()=>{
    // Existing thumbnail handler opens the viewer; this adds the browsing state.
    show(index);
  }));
  function move(step){if(active>=0&&lightbox.classList.contains('open'))show(active+step)}
  previous.addEventListener('click',()=>move(-1));
  next.addEventListener('click',()=>move(1));
  document.addEventListener('keydown',event=>{
    if(!lightbox.classList.contains('open')||active<0)return;
    if(event.key==='ArrowLeft'||event.key==='ArrowRight'){
      event.preventDefault();move(event.key==='ArrowRight'?1:-1);
    }
  });
  document.querySelectorAll('[data-video]').forEach(item=>item.addEventListener('click',()=>{
    active=-1;lightbox.classList.remove('cc-lightbox-photo');
  }));
  function reset(){active=-1;lightbox.classList.remove('cc-lightbox-photo')}
  document.getElementById('close')?.addEventListener('click',reset);
  lightbox.addEventListener('click',event=>{if(event.target===lightbox)reset()});
  document.addEventListener('keydown',event=>{if(event.key==='Escape')reset()});
  let startX=null,startY=null,lastX=null,lastY=null;
  function canSwipe(event){return active>=0&&lightbox.classList.contains('open')&&event.touches&&event.touches.length===1}
  lightbox.addEventListener('touchstart',event=>{
    if(!canSwipe(event))return;
    startX=lastX=event.touches[0].clientX;startY=lastY=event.touches[0].clientY;
  },{passive:true});
  lightbox.addEventListener('touchmove',event=>{
    if(startX===null||!event.touches.length)return;
    lastX=event.touches[0].clientX;lastY=event.touches[0].clientY;
  },{passive:true});
  lightbox.addEventListener('touchend',event=>{
    const endX=event.changedTouches?.[0]?.clientX ?? lastX;
    const endY=event.changedTouches?.[0]?.clientY ?? lastY;
    if(startX===null||endX===null||endY===null){startX=startY=lastX=lastY=null;return;}
    const dx=endX-startX;
    const dy=endY-startY;
    startX=startY=lastX=lastY=null;
    if(Math.abs(dx)>40&&Math.abs(dx)>Math.abs(dy)*1.15)move(dx<0?1:-1);
  },{passive:true});
  lightbox.addEventListener('touchcancel',()=>{startX=startY=lastX=lastY=null},{passive:true});
})();
</script>

<script>
(()=>{const slides=document.querySelector('#showreel-player .cc-reel-slides');document.querySelectorAll('[data-cc-reel-index]').forEach(btn=>btn.addEventListener('click',()=>{const slide=slides?.children[Number(btn.dataset.ccReelIndex)];if(slide)slides.scrollTo({left:slide.offsetLeft,behavior:'smooth'});}));document.querySelectorAll('.cc-provider-thumb').forEach(img=>{const fallback=()=>{img.hidden=true;img.style.display='none';};img.addEventListener('error',fallback);if(img.complete&&!img.naturalWidth)fallback();});})();
</script>
<script src="/p/cc_video_fast_v19.js" defer></script><script id="cc-profile-layout-r22-js">
(()=>{
 for(const id of ['about','attributes','availability','connect','awards']){
  const panel=document.getElementById(id),content=panel?.querySelector('.cc-r22-content'),inner=content?.querySelector('.cc-r22-inner'),button=panel?.querySelector('.cc-r22-toggle');
  if(!panel||!content||!inner||!button)continue;
  panel.classList.add('cc-r22-ready');
  const refresh=()=>{
   if(panel.classList.contains('cc-r22-expanded'))return;
   button.hidden=true;
   button.hidden=inner.getBoundingClientRect().height<=content.clientHeight+1;
  };
  button.addEventListener('click',()=>{
   const expanded=panel.classList.toggle('cc-r22-expanded');
   button.setAttribute('aria-expanded',String(expanded));
   button.textContent=expanded?button.dataset.less:button.dataset.more;
   if(!expanded){refresh();if(panel.getBoundingClientRect().bottom<0)panel.scrollIntoView({block:'start'});}
  });
  refresh();window.addEventListener('resize',refresh,{passive:true});
  if(document.fonts?.ready)document.fonts.ready.then(refresh);
  if(window.ResizeObserver)new ResizeObserver(refresh).observe(inner);
 }
 const film=document.getElementById('filmography');
 if(film){
  const resizeCaptions=()=>{
   film.style.setProperty('--cc-caption-extra','0px');
   const extra=Math.max(0,...Array.from(film.querySelectorAll('.cc-film-caption'),c=>c.scrollHeight-c.clientHeight));
   film.style.setProperty('--cc-caption-extra',Math.ceil(extra)+'px');
  };
  resizeCaptions();window.addEventListener('resize',resizeCaptions,{passive:true});
  if(document.fonts?.ready)document.fonts.ready.then(resizeCaptions);
 }
})();
</script>
<script id="cc-looks-layout-r25-js">
(()=>{
 const panel=document.getElementById('looks');
 if(!panel)return;
 const button=panel.querySelector('.cc-r22-toggle');
 const groups=[...panel.querySelectorAll('.cc-look-col')];
 if(!button||!groups.length)return;
 const chips=groups.flatMap(g=>[...g.querySelectorAll('.chip')]);
 function reveal(){for(const chip of chips){chip.style.visibility='';chip.removeAttribute('aria-hidden');}}
 function refresh(){
  reveal();
  if(panel.classList.contains('cc-r22-expanded'))return;
  let more=false;
  for(const group of groups){
   const boundary=group.getBoundingClientRect().bottom-parseFloat(getComputedStyle(group).paddingBottom)-parseFloat(getComputedStyle(group).borderBottomWidth);
   for(const chip of group.querySelectorAll('.chip')){
    if(chip.getBoundingClientRect().bottom>boundary+0.5){chip.style.visibility='hidden';chip.setAttribute('aria-hidden','true');more=true;}
   }
  }
  button.hidden=!more;
 }
 panel.classList.add('cc-r22-ready');
 button.addEventListener('click',()=>{
  const expanded=panel.classList.toggle('cc-r22-expanded');
  button.setAttribute('aria-expanded',String(expanded));
  button.textContent=expanded?button.dataset.less:button.dataset.more;
  refresh();
  if(!expanded&&button.getBoundingClientRect().bottom<0)panel.scrollIntoView({block:'start'});
 });
 refresh();window.addEventListener('resize',refresh,{passive:true});
 if(document.fonts?.ready)document.fonts.ready.then(refresh);
 if(window.ResizeObserver){const observer=new ResizeObserver(refresh);for(const group of groups){observer.observe(group);const list=group.querySelector('.chips');if(list)observer.observe(list);}}
})();
</script>
<script id="cc-skills-layout-r26-js">
(()=>{
 const panel=document.getElementById('skills');
 if(!panel)return;
 const button=panel.querySelector('.cc-r22-toggle');
 const groups=[...panel.querySelectorAll('.cc-skill-col')];
 if(!button||!groups.length)return;
 const chips=groups.flatMap(g=>[...g.querySelectorAll('.chip')]);
 function reveal(){for(const chip of chips){chip.style.visibility='';chip.removeAttribute('aria-hidden');}}
 function refresh(){
  reveal();
  if(panel.classList.contains('cc-r22-expanded'))return;
  let more=false;
  for(const group of groups){
   const boundary=group.getBoundingClientRect().bottom-parseFloat(getComputedStyle(group).paddingBottom)-parseFloat(getComputedStyle(group).borderBottomWidth);
   for(const chip of group.querySelectorAll('.chip')){
    if(chip.getBoundingClientRect().bottom>boundary+0.5){chip.style.visibility='hidden';chip.setAttribute('aria-hidden','true');more=true;}
   }
  }
  button.hidden=!more;
 }
 panel.classList.add('cc-r22-ready');
 button.addEventListener('click',()=>{
  const expanded=panel.classList.toggle('cc-r22-expanded');
  button.setAttribute('aria-expanded',String(expanded));
  button.textContent=expanded?button.dataset.less:button.dataset.more;
  refresh();
  if(!expanded&&button.getBoundingClientRect().bottom<0)panel.scrollIntoView({block:'start'});
 });
 refresh();window.addEventListener('resize',refresh,{passive:true});
 if(document.fonts?.ready)document.fonts.ready.then(refresh);
 if(window.ResizeObserver){const observer=new ResizeObserver(refresh);for(const group of groups){observer.observe(group);const list=group.querySelector('.chips');if(list)observer.observe(list);}}
})();
</script>
<style id="cc-share-tech-mono-r2">
/* Full profile typography: override earlier component font shorthands. */
:root{--cc-font-profile-mono:"Share Tech Mono","Roboto Mono","Consolas","Courier New",monospace}
html body,html body *:not(svg):not(svg *):not(i[class*="icon"]){
  font-family:var(--cc-font-profile-mono)!important;
}
/* SVG icons and external iframe documents retain their own rendering. */
</style>
<style id="cc-profile-font-sizes-r3">
/* Content typography only; section h2 sizes and hero name/craft are unchanged. */
.hero-info .meta,.hero-info .cc-mobile-details .cc-mobile-detail,
.cc-r2-layout .kv,.cc-r2-layout .kv>span,.cc-r2-layout .kv>strong,
.cc-r2-layout .cc-contact-item small,.cc-r2-layout .cc-contact-item strong,
.cc-r2-layout .fine,.cc-r2-layout .empty,.cc-r2-layout .socials a,
.cc-r2-layout #showreel .reel-editorial p,.tabs a{font-size:14px!important}
.cc-r2-layout #about p{font-size:15px!important;line-height:1.5}
.cc-r2-layout .chip{font-size:13px!important}
.cc-r2-layout .subheading,.cc-r2-layout #skills .cc-skill-col h3,
.cc-r2-layout #looks .cc-look-col h3{font-size:14px!important}
.cc-r2-layout #filmography .cc-film-caption strong{font-size:13px!important}
.cc-r2-layout #filmography .cc-film-caption small,.cc-r2-layout #filmography time{font-size:12px!important}
.cc-r2-layout #about .cc-about-divider{display:block;width:100%;height:0;border:0;border-top:1px solid #8350a2;margin:8px 0 5px;opacity:.85}
/* Reserve a fixed amount of extra space for larger text and divider at each breakpoint. */
.cc-r2-layout{--about-h:240px}
@media(max-width:1050px){.cc-r2-layout{--about-h:260px}}
@media(max-width:650px){.cc-r2-layout{--about-h:320px}}
</style>
<style id="cc-profile-expand-fix-r4">
/* Override ID-specific collapsed heights only when expanded or JS is unavailable. */
.cc-r2-layout > :is(#about,#attributes,#availability,#connect,#awards):is(.cc-r22-expanded,:not(.cc-r22-ready)) {
 height:auto; min-height:var(--cc-panel-h); align-self:start; overflow:visible;
}
.cc-r2-layout > :is(#about,#attributes,#availability,#connect,#awards):is(.cc-r22-expanded,:not(.cc-r22-ready)) .cc-r22-content {
 flex:0 0 auto; height:auto; max-height:none; overflow:visible; overscroll-behavior:auto;
}
.cc-r2-layout > :is(#about,#attributes,#availability,#connect,#awards).cc-r22-ready:not(.cc-r22-expanded) .cc-r22-content {
 overflow:clip; overscroll-behavior:auto; touch-action:pan-y;
}
</style>

<style id="cc-showreel-popup-r5">
.cc-r2-layout #showreel{height:var(--feature-h);min-height:var(--feature-h);overflow:hidden}
.cc-r2-layout #showreel .reel-editorial{flex:0 0 84px;min-height:0;max-height:84px;overflow:clip}
.cc-r2-layout #showreel #showreel-player{position:relative;min-height:0;flex:1 1 0;height:auto;overflow:hidden}
.cc-showreel-launch{position:relative;display:grid;place-items:center;width:100%;height:100%;min-height:0;isolation:isolate;border:0;border-radius:inherit;overflow:hidden;background:radial-gradient(ellipse,#502063,#100b18);color:white;padding:0;cursor:pointer}
.cc-showreel-launch img{position:absolute;inset:0;width:100%;height:100%;object-fit:contain;background:#09060d;z-index:-2}
.cc-showreel-launch:after{content:'';position:absolute;inset:0;background:linear-gradient(transparent 45%,#08050bc9);z-index:-1;pointer-events:none}
.cc-showreel-play{display:grid;place-items:center;width:64px;height:64px;border:1px solid #e0a8ff;border-radius:50%;background:#7926b9e8;font-size:28px;padding-left:4px;box-shadow:0 4px 24px #0008}
.cc-showreel-caption{position:absolute;bottom:12px;left:12px;right:12px;text-align:center;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:14px}
#cc-showreel-dialog{--ratio:1.7777778;--available-h:calc(100vh - 100px);width:min(94vw,1100px,calc(var(--available-h) * var(--ratio)));max-width:none;max-height:none;margin:auto;padding:0;border:1px solid #b760d7;border-radius:14px;background:#100a18;color:#fff;overflow:hidden;box-shadow:0 12px 80px #000a}
@supports(height:100dvh){#cc-showreel-dialog{--available-h:calc(100dvh - 100px)}}
#cc-showreel-dialog[data-ratio="portrait"]{--ratio:.5625}
#cc-showreel-dialog::backdrop{background:#050309e8}
#cc-showreel-dialog .cc-dialog-tools{display:flex;align-items:center;justify-content:flex-end;gap:5px;padding:6px 8px;min-height:42px}
#cc-showreel-dialog .cc-dialog-tools button{background:#301b42;border:1px solid #795090;color:#fff;border-radius:7px;padding:5px 8px;font-size:12px;min-height:30px}
#cc-showreel-dialog .cc-dialog-stage{width:100%;aspect-ratio:var(--ratio);background:#000;overflow:hidden}
#cc-showreel-dialog .cc-dialog-stage iframe,#cc-showreel-dialog .cc-dialog-stage video{display:block;width:100%;height:100%;border:0;object-fit:contain}
@media(max-width:380px){#cc-showreel-dialog .cc-dialog-tools button{font-size:11px;padding:4px 6px}}
</style>
<dialog id="cc-showreel-dialog" aria-label="Showreel video player" data-ratio="landscape">
 <div class="cc-dialog-tools"><button type="button" id="cc-showreel-close" aria-label="Close video player">✕</button></div>
 <div class="cc-dialog-stage"></div>
</dialog>
<script id="cc-showreel-popup-js">
(()=>{
const d=document.getElementById('cc-showreel-dialog'),stage=d.querySelector('.cc-dialog-stage');let trigger=null,oldOverflow='';
function ratio(r){d.dataset.ratio=r==='portrait'?'portrait':'landscape';}
document.querySelectorAll('.cc-showreel-launch, #filmography [data-reel-ratio]').forEach(b=>b.addEventListener('click',()=>{
 if(d.open)return; trigger=b;ratio(b.dataset.reelRatio);oldOverflow=document.body.style.overflow;
 const playerTitle=b.dataset.playerTitle||'Showreel';d.setAttribute('aria-label',playerTitle+' video player');
 const embed=b.dataset.reelEmbed,mp4=b.dataset.reelMp4;
 if(embed){const u=new URL(embed);if(u.origin==='https://www.youtube-nocookie.com')u.searchParams.set('autoplay','1');const f=document.createElement('iframe');f.src=u.href;f.title=playerTitle;f.allow='accelerometer; autoplay; encrypted-media; picture-in-picture; fullscreen';f.allowFullscreen=true;f.referrerPolicy='strict-origin-when-cross-origin';stage.replaceChildren(f);}
 else if(mp4){const v=document.createElement('video');v.controls=true;v.playsInline=true;v.preload='metadata';v.src=mp4;stage.replaceChildren(v);}
 else return;
 d.showModal();document.body.style.overflow='hidden';if(mp4){const v=stage.querySelector('video');if(window.CCVideoFast?.play)window.CCVideoFast.play(v,b.dataset.reelHls||'',mp4);else v.play().catch(()=>{});}
}));
d.querySelector('#cc-showreel-close').addEventListener('click',()=>d.close());d.addEventListener('click',e=>{if(e.target===d){const r=d.getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)d.close();}});
d.addEventListener('close',()=>{stage.replaceChildren();document.body.style.overflow=oldOverflow;trigger?.focus({preventScroll:true});trigger=null;});
// Existing gallery Escape handler also restores body overflow; keep modal scroll lock until close.
d.addEventListener('cancel',e=>{e.preventDefault();d.close();});
})();
</script>
</body></html>
