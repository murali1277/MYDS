<?php
declare(strict_types=1);

/**
 * Public social-preview image for a published Cine Connect profile.
 * Uses only the same public profile and media endpoints as /p/index.php.
 */
function cc_card_fail(int $status=404): never {
    http_response_code($status);
    header('Content-Type: text/plain; charset=utf-8');
    header('Cache-Control: no-store');
    header('X-Content-Type-Options: nosniff');
    exit;
}
function cc_card_api(string $function,string $id,string $project): ?array {
    if (!function_exists('curl_init')) return null;
    $url='https://'.$project.'.supabase.co/functions/v1/'.$function.'?id='.rawurlencode($id);
    $ch=curl_init($url);
    curl_setopt_array($ch,[
        CURLOPT_RETURNTRANSFER=>true,
        CURLOPT_CONNECTTIMEOUT=>5,
        CURLOPT_TIMEOUT=>12,
        CURLOPT_FOLLOWLOCATION=>false,
        CURLOPT_HTTPHEADER=>['Accept: application/json'],
        CURLOPT_USERAGENT=>'CineConnectSocialCard/1.0'
    ]);
    $raw=curl_exec($ch);
    $status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);
    curl_close($ch);
    if($status!==200||!is_string($raw)||strlen($raw)>220000)return null;
    $data=json_decode($raw,true);
    return is_array($data)?$data:null;
}
function cc_card_text(array $data,string $key,string $fallback=''): string {
    $value=$data[$key]??$fallback;
    return is_scalar($value)?trim((string)$value):$fallback;
}
function cc_card_font(bool $bold=false): ?string {
    $files=$bold?[
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
        '/usr/share/fonts/truetype/liberation2/LiberationSans-Bold.ttf',
        '/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf'
    ]:[
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
        '/usr/share/fonts/truetype/liberation2/LiberationSans-Regular.ttf',
        '/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf'
    ];
    foreach($files as $file)if(is_file($file)&&is_readable($file))return $file;
    return null;
}
function cc_card_write($im,string $text,int $x,int $y,int $size,int $color,?string $font,bool $bold=false): void {
    if($font && function_exists('imagettftext')) {
        imagettftext($im,$size,0,$x,$y,$color,$font,$text);
    } else {
        imagestring($im,$bold?5:4,$x,(int)($y-14),substr($text,0,90),$color);
    }
}
function cc_card_crop($source,int $width,int $height) {
    $sw=imagesx($source);$sh=imagesy($source);
    if($sw<1||$sh<1)return null;
    $scale=max($width/$sw,$height/$sh);
    $cw=(int)round($width/$scale);$ch=(int)round($height/$scale);
    $sx=(int)(($sw-$cw)/2);$sy=(int)(($sh-$ch)/2);
    $out=imagecreatetruecolor($width,$height);
    imagecopyresampled($out,$source,0,0,$sx,$sy,$width,$height,$cw,$ch);
    return $out;
}

$id=(string)($_GET['id']??'');
if(!preg_match('/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/iD',$id))cc_card_fail();
if(!extension_loaded('gd')||!function_exists('imagecreatetruecolor'))cc_card_fail(503);

$dev='obeddyfaptdyrhjfsedu';
$prod='nlkkadjcbmnympofjtwr';
$project=$dev;
$profile=cc_card_api('cc-public-profile-read',$id,$dev);
if(!$profile) {
    $profile=cc_card_api('cc-public-profile-read',$id,$prod);
    $project=$prod;
}
if(!is_array($profile)||strtolower(cc_card_text($profile,'id'))!==strtolower($id))cc_card_fail();

$manifest=cc_card_api('cc-public-profile-media-manifest',$id,$project);
if(!is_array($manifest)||empty($manifest['media_enabled']))$manifest=[];

$name=cc_card_text($profile,'name','Cine Connect Professional');
$city=cc_card_text($profile,'city');
$state=cc_card_text($profile,'state');
$country=cc_card_text($profile,'country');
$location=implode(', ',array_filter([$city,$state,$country],static fn($v)=>$v!==''));
$crafts=is_array($profile['crafts']??null)?$profile['crafts']:[];
$craftLabels=[
 'acting'=>'Actor','direction'=>'Director','editing'=>'Editor','cinematography'=>'Cinematographer',
 'producer'=>'Producer','music'=>'Music Director','anchors'=>'Anchor','dubbing'=>'Dubbing Artist',
 'costume_design'=>'Costume Designer','event_managers'=>'Event Manager','writers_lyricist'=>'Writer / Lyricist'
];
$craftNames=[];
foreach($crafts as $craft) {
    if(!is_array($craft))continue;
    $key=strtolower(trim((string)($craft['key']??'')));
    $key=preg_replace('/^craft_/','',$key);
    if($key==='')continue;
    $label=$craftLabels[$key]??ucwords(str_replace('_',' ',$key));
    if(!in_array($label,$craftNames,true))$craftNames[]=$label;
}
usort($craftNames,static function($a,$b)use($crafts,$craftLabels){
    $primary='';
    foreach($crafts as $c)if(is_array($c)&&!empty($c['primary'])) {
        $k=preg_replace('/^craft_/','',strtolower(trim((string)($c['key']??''))));
        $primary=$craftLabels[$k]??ucwords(str_replace('_',' ',$k));
        break;
    }
    return $a===$primary?-1:($b===$primary?1:0);
});
$craftLine=$craftNames?implode('  •  ',array_slice($craftNames,0,3)):'Cinema Professional';
$verified=($profile['verified']??false)===true || ($profile['is_verified']??false)===true;

$W=1200;$H=630;
$im=imagecreatetruecolor($W,$H);
if(!$im)cc_card_fail(503);
imageantialias($im,true);
$bg1=imagecolorallocate($im,22,13,34);
$bg2=imagecolorallocate($im,53,20,76);
$purple=imagecolorallocate($im,151,76,205);
$gold=imagecolorallocate($im,222,184,112);
$white=imagecolorallocate($im,250,246,255);
$muted=imagecolorallocate($im,207,188,220);
$deep=imagecolorallocate($im,12,8,20);
$accent=imagecolorallocate($im,181,111,231);
for($y=0;$y<$H;$y++){
    $t=$y/$H;
    $r=(int)(22+31*$t);$g=(int)(13+7*$t);$b=(int)(34+42*$t);
    $c=imagecolorallocate($im,$r,$g,$b);
    imageline($im,0,$y,$W,$y,$c);
}
imagefilledellipse($im,1080,90,460,460,imagecolorallocatealpha($im,120,65,160,90));
imagefilledellipse($im,1050,80,310,310,imagecolorallocatealpha($im,155,92,205,105));
imagerectangle($im,22,22,$W-23,$H-23,$purple);
imagerectangle($im,30,30,$W-31,$H-31,imagecolorallocate($im,91,57,113));

$regular=cc_card_font(false);$bold=cc_card_font(true);
cc_card_write($im,'CINE CONNECT',70,95,28,$gold,$bold,true);
cc_card_write($im,'THE CINEMA ECOSYSTEM',72,128,13,$muted,$regular);
imageline($im,72,155,1125,155,$purple);

$photoBytes=false;
if(!empty($manifest['profile_photo']) && function_exists('curl_init')) {
    $photoUrl='https://www.cineconnect.cc/p/media.php?id='.rawurlencode($id).'&kind=photo';
    $ch=curl_init($photoUrl);
    curl_setopt_array($ch,[
        CURLOPT_RETURNTRANSFER=>true,CURLOPT_CONNECTTIMEOUT=>4,CURLOPT_TIMEOUT=>9,
        CURLOPT_FOLLOWLOCATION=>false,CURLOPT_HTTPHEADER=>['Accept: image/jpeg,image/png,image/webp'],
        CURLOPT_USERAGENT=>'CineConnectSocialCard/1.0'
    ]);
    $bytes=curl_exec($ch);$status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);
    $type=(string)curl_getinfo($ch,CURLINFO_CONTENT_TYPE);curl_close($ch);
    if($status===200&&is_string($bytes)&&strlen($bytes)>0&&strlen($bytes)<12000000&&str_starts_with($type,'image/'))$photoBytes=$bytes;
}
// Render the profile portrait into a transparent 260px circular crop.
$photo=imagecreatetruecolor(260,260);
imagealphablending($photo,false);
imagesavealpha($photo,true);
$transparent=imagecolorallocatealpha($photo,0,0,0,127);
imagefill($photo,0,0,$transparent);

if(is_string($photoBytes)) {
    $source=@imagecreatefromstring($photoBytes);
    if($source){
        $crop=cc_card_crop($source,260,260);
        if($crop){imagecopy($photo,$crop,0,0,0,0,260,260);imagedestroy($crop);}
        imagedestroy($source);
    }
} else {
    $silhouette=imagecolorallocatealpha($photo,92,58,115,0);
    imagefilledellipse($photo,130,92,92,92,$silhouette);
    imagefilledellipse($photo,130,258,220,190,$silhouette);
}

// Make the four corners transparent so the portrait displays as a true circle.
$transparentPixel=imagecolorallocatealpha($photo,0,0,0,127);
$radiusSquared=130*130;
for($py=0;$py<260;$py++){
    for($px=0;$px<260;$px++){
        $dx=$px-129.5;$dy=$py-129.5;
        if(($dx*$dx)+($dy*$dy)>$radiusSquared){
            imagesetpixel($photo,$px,$py,$transparentPixel);
        }
    }
}

imagealphablending($im,true);
imagecopy($im,$photo,78,225,0,0,260,260);
imageellipse($im,208,355,262,262,$gold);
imagedestroy($photo);

$textX=390;
cc_card_write($im,$name,$textX,275,40,$white,$bold,true);
if($verified){
    imagefilledellipse($im,1120,260,28,28,imagecolorallocate($im,35,190,132));
    cc_card_write($im,'V',$textX+min(570,strlen($name)*21),272,16,$white,$bold,true);
}
cc_card_write($im,$craftLine,$textX,330,20,$gold,$bold);
if($location!=='')cc_card_write($im,$location,$textX,375,17,$muted,$regular);
imageline($im,$textX,410,1100,410,$purple);
cc_card_write($im,'DISCOVER THE PROFESSIONAL PROFILE', $textX,455,15,$muted,$bold,true);
cc_card_write($im,'www.cineconnect.cc', $textX,505,25,$white,$bold,true);
cc_card_write($im,'Connect • Collaborate • Create', $textX,540,15,$gold,$regular);

header('Content-Type: image/png');
header('Content-Disposition: inline; filename="cine-connect-profile.png"');
header('X-Content-Type-Options: nosniff');
header('Referrer-Policy: no-referrer');
header('Cache-Control: public, max-age=300, s-maxage=300');
if($project===$dev)header('Cache-Control: no-store');
imagepng($im,null,7);
imagedestroy($im);
