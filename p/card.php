<?php
declare(strict_types=1);

/**
 * Cine Connect profile visiting card.
 * Visual master: /Profile Visiting Card.jpeg (3:2 landscape).
 * Typography: Roboto, matching the Flutter production ThemeData default.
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
    curl_setopt_array($ch,[CURLOPT_RETURNTRANSFER=>true,CURLOPT_CONNECTTIMEOUT=>5,CURLOPT_TIMEOUT=>12,CURLOPT_FOLLOWLOCATION=>false,CURLOPT_HTTPHEADER=>['Accept: application/json'],CURLOPT_USERAGENT=>'CineConnectSocialCard/2.0']);
    $raw=curl_exec($ch);$status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);curl_close($ch);
    if($status!==200||!is_string($raw)||strlen($raw)>220000)return null;
    $data=json_decode($raw,true);
    return is_array($data)?$data:null;
}
function cc_card_text(array $data,string $key,string $fallback=''): string {
    $value=$data[$key]??$fallback;
    return is_scalar($value)?trim((string)$value):$fallback;
}
function cc_card_font(bool $bold=false): ?string {
    $base=__DIR__.'/fonts/';
    $files=$bold?[
        $base.'Roboto-Bold.ttf',$base.'Roboto.ttf',__DIR__.'/../assets/cc_theme_fonts/roboto/Roboto-Bold.ttf',__DIR__.'/../assets/cc_theme_fonts/roboto/Roboto.ttf',
        '/usr/share/fonts/truetype/roboto/Roboto-Bold.ttf','/usr/share/fonts/truetype/roboto/unhinted/RobotoTTF/Roboto-Bold.ttf',
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf','/usr/share/fonts/truetype/liberation2/LiberationSans-Bold.ttf'
    ]:[
        $base.'Roboto-Regular.ttf',$base.'Roboto.ttf',__DIR__.'/../assets/cc_theme_fonts/roboto/Roboto.ttf',
        '/usr/share/fonts/truetype/roboto/Roboto-Regular.ttf','/usr/share/fonts/truetype/roboto/unhinted/RobotoTTF/Roboto-Regular.ttf',
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf','/usr/share/fonts/truetype/liberation2/LiberationSans-Regular.ttf'
    ];
    foreach($files as $file)if(is_file($file)&&is_readable($file))return $file;
    return null;
}
function cc_card_text_width(string $text,int $size,?string $font): int {
    if($font&&function_exists('imagettfbbox')){$box=imagettfbbox($size,0,$font,$text);return (int)abs($box[2]-$box[0]);}
    return (int)(strlen($text)*$size*.58);
}
function cc_card_write($im,string $text,int $x,int $baseline,int $size,int $color,?string $font): void {
    if($font&&function_exists('imagettftext'))imagettftext($im,$size,0,$x,$baseline,$color,$font,$text);
    else imagestring($im,5,$x,max(0,$baseline-16),substr($text,0,100),$color);
}
function cc_card_fit(string $text,int $maxWidth,int $start,int $min,?string $font): int {
    for($s=$start;$s>$min;$s--)if(cc_card_text_width($text,$s,$font)<=$maxWidth)return $s;
    return $min;
}
function cc_card_crop($source,int $width,int $height) {
    // Cover the square frame and crop equally from all four sides.
    // The source crop's exact midpoint is aligned with the circle's midpoint.
    $sw=imagesx($source);$sh=imagesy($source);if($sw<1||$sh<1)return null;
    $scale=max($width/$sw,$height/$sh);
    $cropW=max(1,min($sw,(int)floor($width/$scale)));
    $cropH=max(1,min($sh,(int)floor($height/$scale)));
    $srcX=(int)floor(($sw-$cropW)/2);
    $srcY=(int)floor(($sh-$cropH)/2);
    $out=imagecreatetruecolor($width,$height);
    imagecopyresampled($out,$source,0,0,$srcX,$srcY,$width,$height,$cropW,$cropH);
    return $out;
}
function cc_card_round_rect($im,int $x1,int $y1,int $x2,int $y2,int $r,int $color): void {
    imagefilledrectangle($im,$x1+$r,$y1,$x2-$r,$y2,$color);
    imagefilledrectangle($im,$x1,$y1+$r,$x2,$y2-$r,$color);
    imagefilledellipse($im,$x1+$r,$y1+$r,$r*2,$r*2,$color);
    imagefilledellipse($im,$x2-$r,$y1+$r,$r*2,$r*2,$color);
    imagefilledellipse($im,$x1+$r,$y2-$r,$r*2,$r*2,$color);
    imagefilledellipse($im,$x2-$r,$y2-$r,$r*2,$r*2,$color);
}
function cc_card_draw_logo($im,int $x,int $y,int $white,?string $bold,string $logoPath): void {
    // Use the exact official app icon; never redraw or approximate its overlapping C artwork.
    if(is_file($logoPath)&&is_readable($logoPath)&&function_exists('imagecreatefrompng')){
        $logo=@imagecreatefrompng($logoPath);
        if($logo){
            $size=62;
            imagealphablending($im,true);
            imagecopyresampled($im,$logo,$x,$y-5,0,0,$size,$size,imagesx($logo),imagesy($logo));
            imagedestroy($logo);
        }
    }
    cc_card_write($im,'CINE CONNECT',$x+76,$y+35,29,$white,$bold);
}
function cc_card_draw_verified($im,int $cx,int $cy,int $r,int $green,int $dark): void {
    // Scalloped verification seal with a clear checkmark.
    for($i=0;$i<12;$i++){
        $a=deg2rad($i*30);
        imagefilledellipse($im,(int)round($cx+cos($a)*($r-2)),(int)round($cy+sin($a)*($r-2)),13,13,$green);
    }
    $sealSize=(int)round($r*1.55);
    imagefilledellipse($im,$cx,$cy,$sealSize,$sealSize,$green);
    imagesetthickness($im,5);
    imageline($im,$cx-11,$cy,$cx-3,$cy+8,$dark);
    imageline($im,$cx-3,$cy+8,$cx+13,$cy-10,$dark);
    imagesetthickness($im,1);
}

$id=(string)($_GET['id']??'');
if(!preg_match('/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/iD',$id))cc_card_fail();
if(!extension_loaded('gd')||!function_exists('imagecreatetruecolor'))cc_card_fail(503);

$dev='obeddyfaptdyrhjfsedu';$prod='nlkkadjcbmnympofjtwr';$project=$dev;
$profile=cc_card_api('cc-public-profile-read',$id,$dev);
if(!$profile){$profile=cc_card_api('cc-public-profile-read',$id,$prod);$project=$prod;}
if(!is_array($profile)||strtolower(cc_card_text($profile,'id'))!==strtolower($id))cc_card_fail();
$manifest=cc_card_api('cc-public-profile-media-manifest',$id,$project);
if(!is_array($manifest)||empty($manifest['media_enabled']))$manifest=[];

$name=cc_card_text($profile,'name','Cine Connect Professional');
$city=cc_card_text($profile,'city');$state=cc_card_text($profile,'state');$country=cc_card_text($profile,'country');
$location=implode(', ',array_filter([$city,$state,$country],static fn($v)=>$v!==''));
$crafts=is_array($profile['crafts']??null)?$profile['crafts']:[];
$craftLabels=['acting'=>'Actor / Actress','direction'=>'Director','editing'=>'Editor','cinematography'=>'Cinematographer','producer'=>'Producer','music'=>'Music Director','anchors'=>'Anchor','dubbing'=>'Dubbing Artist','costume_design'=>'Costume Designer','event_managers'=>'Event Manager','writers_lyricist'=>'Writer / Lyricist'];
$craftNames=[];$primaryCraft='';
foreach($crafts as $craft){
    if(!is_array($craft))continue;
    $key=strtolower(trim((string)($craft['key']??'')));$key=preg_replace('/^craft_/','',$key);
    if($key==='')continue;
    $label=$craftLabels[$key]??ucwords(str_replace('_',' ',$key));
    if(!in_array($label,$craftNames,true))$craftNames[]=$label;
    if(!empty($craft['primary']))$primaryCraft=$label;
}
if($primaryCraft!==''){$craftNames=array_values(array_unique(array_merge([$primaryCraft],array_diff($craftNames,[$primaryCraft]))));}
$craftLine=$craftNames?implode('  •  ',array_slice($craftNames,0,3)):'Cinema Professional';
$verified=($profile['verified']??false)===true||($profile['is_verified']??false)===true;

$W=1200;$H=800;$im=imagecreatetruecolor($W,$H);if(!$im)cc_card_fail(503);
imageantialias($im,true);
$white=imagecolorallocate($im,250,247,255);$lavender=imagecolorallocate($im,207,190,231);
$purple=imagecolorallocate($im,151,76,205);$purpleBright=imagecolorallocate($im,174,101,224);
$green=imagecolorallocate($im,45,205,139);$ink=imagecolorallocate($im,14,27,25);
for($y=0;$y<$H;$y++){
    $t=$y/$H;$r=(int)(34-16*$t);$g=(int)(15-6*$t);$b=(int)(54-12*$t);
    $c=imagecolorallocate($im,$r,$g,$b);imageline($im,0,$y,$W,$y,$c);
}
imagefilledellipse($im,1030,360,680,680,imagecolorallocatealpha($im,104,54,143,94));
imagefilledellipse($im,1090,360,470,470,imagecolorallocatealpha($im,128,69,168,105));
cc_card_round_rect($im,20,20,$W-20,$H-20,42,$purple);
cc_card_round_rect($im,24,24,$W-24,$H-24,39,imagecolorallocate($im,32,15,48));
cc_card_round_rect($im,31,31,$W-31,$H-31,34,imagecolorallocate($im,93,48,121));

$regular=cc_card_font(false);$bold=cc_card_font(true);
cc_card_draw_logo($im,82,82,$white,$bold,__DIR__.'/ccconnect_app.png');

// Portrait: round crop with a blue-violet disc behind it.
$photoBytes=false;
if(!empty($manifest['profile_photo'])&&function_exists('curl_init')){
    $photoUrl='https://www.cineconnect.cc/p/media.php?id='.rawurlencode($id).'&kind=photo';
    $ch=curl_init($photoUrl);
    curl_setopt_array($ch,[CURLOPT_RETURNTRANSFER=>true,CURLOPT_CONNECTTIMEOUT=>4,CURLOPT_TIMEOUT=>9,CURLOPT_FOLLOWLOCATION=>false,CURLOPT_HTTPHEADER=>['Accept: image/jpeg,image/png,image/webp'],CURLOPT_USERAGENT=>'CineConnectSocialCard/2.0']);
    $bytes=curl_exec($ch);$status=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);$type=(string)curl_getinfo($ch,CURLINFO_CONTENT_TYPE);curl_close($ch);
    if($status===200&&is_string($bytes)&&strlen($bytes)>0&&strlen($bytes)<12000000&&str_starts_with($type,'image/'))$photoBytes=$bytes;
}
$photoSize=270;$photo=imagecreatetruecolor($photoSize,$photoSize);
imagealphablending($photo,false);imagesavealpha($photo,true);$clear=imagecolorallocatealpha($photo,0,0,0,127);imagefill($photo,0,0,$clear);
if(is_string($photoBytes)){
    $source=@imagecreatefromstring($photoBytes);
    if($source){$crop=cc_card_crop($source,$photoSize,$photoSize);if($crop){imagecopy($photo,$crop,0,0,0,0,$photoSize,$photoSize);imagedestroy($crop);}imagedestroy($source);}
}else{
    $sil=imagecolorallocatealpha($photo,92,58,139,0);
    imagefilledellipse($photo,135,94,96,96,$sil);imagefilledellipse($photo,135,274,225,210,$sil);
}
$radius=135;$clearPixel=imagecolorallocatealpha($photo,0,0,0,127);
for($py=0;$py<$photoSize;$py++)for($px=0;$px<$photoSize;$px++){
    $dx=$px-($radius-.5);$dy=$py-($radius-.5);
    if($dx*$dx+$dy*$dy>$radius*$radius)imagesetpixel($photo,$px,$py,$clearPixel);
}
imagealphablending($im,true);
imagefilledellipse($im,225,445,318,318,imagecolorallocate($im,55,101,177));
imagecopy($im,$photo,90,310,0,0,$photoSize,$photoSize);
imagesetthickness($im,4);imageellipse($im,225,445,276,276,$purpleBright);imagesetthickness($im,1);
imagedestroy($photo);

// Name and role hierarchy. Long names are scaled to fit without clipping.
$textX=430;$nameMax=625;$nameSize=cc_card_fit($name,$nameMax,57,34,$bold);
$words=preg_split('/\s+/u',trim($name))?:[$name];$lines=[];$line='';
foreach($words as $word){
    $candidate=$line===''?$word:$line.' '.$word;
    if($line!==''&&cc_card_text_width($candidate,$nameSize,$bold)>$nameMax){$lines[]=$line;$line=$word;}else{$line=$candidate;}
}
if($line!=='')$lines[]=$line;
$lines=array_slice($lines,0,2);$nameBase=count($lines)>1?365:400;
foreach($lines as $i=>$lineText)cc_card_write($im,$lineText,$textX,$nameBase+$i*68,$nameSize,$white,$bold);
if($verified)cc_card_draw_verified($im,1090,$nameBase-23,27,$green,$ink);
$craftY=$nameBase+(count($lines)-1)*68+72;
$craftSize=cc_card_fit($craftLine,690,27,18,$regular);
cc_card_write($im,$craftLine,$textX,$craftY,$craftSize,$lavender,$regular);

// Location pin and location text.
if($location!==''){
    $pinX=$textX+9;$pinY=$craftY+65;
    imagefilledellipse($im,$pinX,$pinY,22,22,$purpleBright);
    imagefilledellipse($im,$pinX,$pinY,8,8,$white);
    imagefilledpolygon($im,[$pinX-7,$pinY+5,$pinX+7,$pinY+5,$pinX,$pinY+20],3,$purpleBright);
    $locSize=cc_card_fit($location,690,22,16,$regular);
    cc_card_write($im,$location,$textX+34,$pinY+8,$locSize,$lavender,$regular);
}
$tagline='THE CINEMA ECOSYSTEM';
$tagSize=18;$tagX=88;$tagY=716;
cc_card_write($im,$tagline,$tagX,$tagY,$tagSize,$lavender,$regular);
$wordmark='CINE CONNECT';
$wordWidth=cc_card_text_width($wordmark,15,$regular);
cc_card_write($im,$wordmark,$W-90-$wordWidth,716,15,$purpleBright,$regular);

header('Content-Type: image/png');
header('Content-Disposition: inline; filename="cine-connect-profile.png"');
header('X-Content-Type-Options: nosniff');
header('Referrer-Policy: no-referrer');
header('Cache-Control: public, max-age=300, s-maxage=300');
if($project===$dev)header('Cache-Control: no-store');
imagepng($im,null,7);imagedestroy($im);
