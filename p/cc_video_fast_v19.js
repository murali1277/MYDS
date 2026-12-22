/* Cine Connect shared public profile — v21 mobile adaptive playback.
 * Desktop retains the v20 immediate MP4 behavior.
 * Mobile prefers authorized HLS at a low starting rendition, falling back
 * quickly to the existing authorized MP4. No URL or authorization changes.
 */
(() => {
  'use strict';
  const HLS_JS = 'https://cdn.jsdelivr.net/npm/hls.js@1.5.18/dist/hls.min.js';
  const mobile = matchMedia('(max-width: 720px), (pointer: coarse)').matches;
  const sessions = new WeakMap();
  let hlsLoader;
  const absolute = x => { try { return new URL(x, document.baseURI).href; } catch (_) { return x; } };
  const loadLibrary = () => {
    if (window.Hls) return Promise.resolve(window.Hls);
    if (hlsLoader) return hlsLoader;
    hlsLoader = new Promise((resolve, reject) => {
      const s = document.createElement('script');
      s.src = HLS_JS;
      s.async = true;
      s.crossOrigin = 'anonymous';
      s.onload = () => window.Hls ? resolve(window.Hls) : reject(Error('HLS library missing'));
      s.onerror = () => reject(Error('HLS library unavailable'));
      document.head.appendChild(s);
    }).catch(e => { hlsLoader = null; throw e; });
    return hlsLoader;
  };
  function clear(video) {
    const state = sessions.get(video);
    if (!state) return;
    sessions.delete(video);
    state.cancelled = true;
    if (state.timeout) clearTimeout(state.timeout);
    if (state.engine) { try { state.engine.destroy(); } catch (_) {} }
    if (state.errorListener) video.removeEventListener('error', state.errorListener);
  }
  function mp4(video, url) {
    if (!url) return Promise.reject(Error('No public video available'));
    const existing = sessions.get(video);
    if (existing && existing.mode === 'mp4' && existing.url === url && !video.error) return video.play();
    clear(video);
    sessions.set(video, {mode:'mp4',url,cancelled:false});
    if (absolute(video.currentSrc || video.src || '') !== absolute(url)) {
      video.pause();
      video.src = url;
      video.preload = 'metadata';
      video.load();
    }
    return video.play();
  }
  async function play(video, hlsUrl, mp4Url) {
    if (!(video instanceof HTMLVideoElement) || !video.isConnected) return;
    const fallbackUrl = mp4Url || video.dataset.fallbackMp4 || video.dataset.video || '';
    const adaptiveUrl = hlsUrl || video.dataset.fastHls || '';
    if (!mobile || !adaptiveUrl) return mp4(video, fallbackUrl);
    const current = sessions.get(video);
    if (current && current.mode === 'hls' && !current.cancelled) return video.play();
    if (current && current.mode === 'starting' && !current.cancelled) return current.promise;
    // Mobile Safari / iPhone: native adaptive decoding (no additional JS dependency).
    if (video.canPlayType('application/vnd.apple.mpegurl')) {
      clear(video);
      const state = {mode:'starting', cancelled:false, timeout:null, errorListener:null};
      sessions.set(video,state);
      const switchToMp4 = () => {
        if (sessions.get(video) !== state || state.cancelled) return Promise.resolve();
        return mp4(video, fallbackUrl);
      };
      state.errorListener = () => { switchToMp4().catch(()=>{}); };
      video.addEventListener('error', state.errorListener, {once:true});
      video.pause();video.src = adaptiveUrl;video.preload = 'metadata';video.load();
      state.promise = video.play().then(() => {
        if (sessions.get(video) === state) state.mode='hls';
      }).catch(switchToMp4);
      return state.promise;
    }
    // Android/other mobile: HLS.js starts from the lowest available rendition.
    const state = {mode:'starting',cancelled:false,engine:null,timeout:null,promise:null};
    sessions.set(video,state);
    state.promise = (async () => {
      let Hls;
      try { Hls = await Promise.race([
        loadLibrary(),
        new Promise((_,reject)=>setTimeout(()=>reject(Error('HLS library timeout')),2500))
      ]); } catch (_) {
        if (!state.cancelled) return mp4(video,fallbackUrl);
        return;
      }
      if (state.cancelled || sessions.get(video)!==state) return;
      if (!Hls.isSupported()) return mp4(video,fallbackUrl);
      return new Promise((resolve,reject) => {
        let settled=false;
        const finish = (work) => {
          if (settled || state.cancelled || sessions.get(video)!==state) return;
          settled=true;
          if (state.timeout) clearTimeout(state.timeout);
          Promise.resolve().then(work).then(resolve,reject);
        };
        const fail = () => finish(() => mp4(video,fallbackUrl));
        const engine = new Hls({
          enableWorker:true,
          lowLatencyMode:false,
          startLevel:0,
          capLevelToPlayerSize:true,
          maxBufferLength:10,
          maxMaxBufferLength:20,
          backBufferLength:5,
          manifestLoadingTimeOut:3500,
          levelLoadingTimeOut:3500,
          fragLoadingTimeOut:8000
        });
        state.engine=engine;
        state.timeout=setTimeout(fail,4500);
        engine.on(Hls.Events.ERROR, (_evt, data)=>{if(data?.fatal)fail();});
        engine.on(Hls.Events.MANIFEST_PARSED,()=>finish(async()=>{
          state.mode='hls';
          try { await video.play(); } catch (_) { return mp4(video,fallbackUrl); }
        }));
        video.pause();
        video.removeAttribute('src');
        // Remove any existing MP4 child source to prevent concurrent downloads.
        video.querySelectorAll('source').forEach(s=>s.remove());
        engine.attachMedia(video);
        engine.on(Hls.Events.MEDIA_ATTACHED,()=>engine.loadSource(adaptiveUrl));
      });
    })();
    return state.promise;
  }
  window.CCVideoFast={play,clear};
  document.addEventListener('DOMContentLoaded',()=>{
    if(!mobile)return;
    const v=document.querySelector('#showreel-player video');
    if(!v || !v.dataset.fastHls)return;
    v.preload='none';
    let intercepted=false;
    // Cover direct use of the native Play control as well as the page's Play button.
    v.addEventListener('play',()=>{
      if(intercepted || sessions.has(v))return;
      intercepted=true;
      v.pause();
      play(v,v.dataset.fastHls,v.dataset.fallbackMp4).catch(()=>{});
    },{once:true});
  });
})();
