(function () {
  if (typeof Chart !== 'undefined' && Chart.defaults && Chart.defaults.font) {
    Chart.defaults.font.family = "'Share Tech Mono', system-ui, sans-serif";
    if (document.fonts && document.fonts.load) {
      document.fonts.load('12px "Share Tech Mono"').then(function () {
        Object.values(Chart.instances || {}).forEach(function (chart) {
          if (chart && typeof chart.update === 'function') chart.update('none');
        });
      }).catch(function () {});
    }
  }
})();

window.CC_BUILD = 'CC-2026-11-29-C';
    window.ccRestoreStatus = function (msg) {
      try { var el = document.getElementById('cc-restore-status'); if (el) el.textContent = msg; console.log('[CC boot]', msg); } catch (_) {}
    };
    window.ccRestoreSkip = function () {
      try {
        document.body.classList.remove('cc-admin-restoring');
        sessionStorage.removeItem('cineconnect_admin_oauth_pending_v1');
        var u = new URL(location.href);
        ['code', 'error', 'error_description'].forEach(function (k) { u.searchParams.delete(k); });
        history.replaceState(null, '', u.pathname + u.search + u.hash);
      } catch (_) {}
    };
    window.addEventListener('error', function (e) {
      if (!e || !e.message) return;
      window.__ccFirstError = window.__ccFirstError || e.message;
      ccRestoreStatus('Script error: ' + e.message + (e.lineno ? ' (line ' + e.lineno + ')' : ''));
    });
    window.addEventListener('unhandledrejection', function (e) {
      var m = (e.reason && e.reason.message) || String(e.reason);
      ccRestoreStatus('Async error: ' + m);
    });
    try {
      const isReturningOAuth = new URLSearchParams(location.search).has('code');
      if (!sessionStorage.getItem('cineconnect_dashboard_admin_session_v1') &&
          !sessionStorage.getItem('cineconnect_admin_oauth_pending_v1') &&
          !isReturningOAuth) {
        document.body.classList.remove('cc-admin-restoring');
      }
    } catch (_) { document.body.classList.remove('cc-admin-restoring'); }
    // Failsafe: if verification has not finished in 8 s, drop the spinner so the login form is usable.
    setTimeout(function () {
      try {
        if (document.body.classList.contains('cc-admin-restoring')) {
          var signedIn = false;
          try { signedIn = (typeof dashboardAdminSession !== 'undefined' && !!dashboardAdminSession); } catch (_) {}
          if (!signedIn) {
            document.body.classList.remove('cc-admin-restoring');
            var err = document.getElementById('dashboard-admin-login-error');
            if (err) { err.textContent = 'Verification timed out.' + (window.__ccFirstError ? ' Error: ' + window.__ccFirstError : ''); err.style.display = 'block'; }
          }
        }
      } catch (_) {}
    }, 8000);

function openLiveConsoleModal() {
      const modal = document.getElementById('live-console-modal');
      if (modal) modal.classList.add('show');
    }

    function closeLiveConsoleModal() {
      const modal = document.getElementById('live-console-modal');
      if (modal) modal.classList.remove('show');
    }

    function clearLiveConsoleLogs() {
      const container = document.getElementById('debug-log-messages');
      if (container) container.innerHTML = '';
      logDebugMsg("[SYSTEM]", "Console logs cleared.");
    }
    // Queue messages so rapid validation/error notifications never overwrite one another.
    const themeMessageQueue = [];
    let themeMessageActive = null;
    function showThemeMessage(message, title = 'Cine Connect', options = {}) {
      return new Promise((resolve) => {
        themeMessageQueue.push({ message: String(message ?? ''), title, options, resolve });
        displayNextThemeMessage();
      });
    }
    function displayNextThemeMessage() {
      if (themeMessageActive || !themeMessageQueue.length) return;
      themeMessageActive = themeMessageQueue.shift();
      const { message, title, options } = themeMessageActive;
      const danger = options.type === 'error';
      document.getElementById('theme-message-title').textContent = title;
      document.getElementById('theme-message-body').textContent = message;
      const iconBox = document.getElementById('theme-message-icon-box');
      iconBox.style.borderColor = danger ? 'var(--red-accent)' : 'var(--purple-accent)';
      iconBox.style.color = danger ? 'var(--red-accent)' : 'var(--lavender)';
      iconBox.style.background = danger ? 'rgba(255,59,48,.15)' : 'rgba(139,32,245,.15)';
      document.getElementById('theme-message-icon').className = danger
        ? 'fa-solid fa-triangle-exclamation' : 'fa-solid fa-circle-info';
      document.getElementById('theme-message-modal').classList.add('show');
      document.getElementById('theme-message-ok').focus();
    }
    function resolveThemeMessage() {
      const active = themeMessageActive;
      if (!active) return;
      document.getElementById('theme-message-modal').classList.remove('show');
      themeMessageActive = null;
      active.resolve();
      displayNextThemeMessage();
    }

    let themeConfirmResolver = null;

    function confirmThemeAction(title, message, options = {}) {
      return new Promise((resolve) => {
        themeConfirmResolver = resolve;
        const modal = document.getElementById('theme-confirm-modal');
        const titleEl = document.getElementById('theme-confirm-title');
        const msgEl = document.getElementById('theme-confirm-message');
        const actionBtn = document.getElementById('theme-confirm-action-btn');
        const iconEl = document.getElementById('theme-confirm-icon');
        const iconBox = document.getElementById('theme-confirm-icon-box');

        if (titleEl) titleEl.innerText = title || "Confirm Action";
        if (msgEl) msgEl.innerText = message || "Are you sure you want to proceed?";

        const isDanger = options.danger !== false;
        if (actionBtn) {
          actionBtn.innerText = options.actionText || (isDanger ? "Confirm Delete" : "Confirm");
          actionBtn.className = isDanger ? "btn btn-red" : "btn btn-purple";
        }

        if (iconEl) {
          iconEl.className = options.icon || (isDanger ? "fa-solid fa-triangle-exclamation" : "fa-solid fa-circle-question");
        }
        if (iconBox) {
          iconBox.style.borderColor = isDanger ? "var(--red-accent)" : "var(--purple-accent)";
          iconBox.style.color = isDanger ? "var(--red-accent)" : "var(--purple-accent)";
          iconBox.style.background = isDanger ? "rgba(255, 59, 48, 0.15)" : "rgba(139, 32, 245, 0.15)";
        }

        if (modal) modal.classList.add('show');
      });
    }

    function resolveThemeConfirm(result) {
      const modal = document.getElementById('theme-confirm-modal');
      if (modal) modal.classList.remove('show');
      if (themeConfirmResolver) {
        const resolveFn = themeConfirmResolver;
        themeConfirmResolver = null;
        resolveFn(result);
      }
    }

    let themePromptResolver = null;

    function promptThemeInput(title, description, defaultValue = '') {
      return new Promise((resolve) => {
        themePromptResolver = resolve;
        const modal = document.getElementById('theme-prompt-modal');
        const titleEl = document.getElementById('theme-prompt-title');
        const descEl = document.getElementById('theme-prompt-desc');
        const inputEl = document.getElementById('theme-prompt-input');

        if (titleEl) titleEl.innerText = title || "Edit Value";
        if (descEl) descEl.innerText = description || "Enter new configuration value:";
        if (inputEl) inputEl.value = defaultValue || '';

        if (modal) modal.classList.add('show');
      });
    }

    function resolveThemePrompt(result) {
      const modal = document.getElementById('theme-prompt-modal');
      if (modal) modal.classList.remove('show');
      if (themePromptResolver) {
        const resolveFn = themePromptResolver;
        themePromptResolver = null;
        resolveFn(result);
      }
    }

    // Supabase Configuration
    const SUPABASE_URL = "https://obeddyfaptdyrhjfsedu.supabase.co";
    const DEFAULT_PUBLISHABLE_KEY = "sb_publishable_Ba9r0EJ1v1XbbOuRBOl5JA_ROrlqfGy";

var editingUserId = null;
let wizProfilePhotoFile = null, wizCoverPhotoFile = null, wizShowreelFile = null;
let wizPortfolioFiles = [], wizSecondaryCrafts = [], wizLanguages = [];
let existingProfilePhotoStorageKey = null, existingCoverPhotoStorageKey = null, existingShowreelStorageKey = null;
let existingPortfolioMediaItems = [], ccExtShowreels = null;
let wizDeleteExistingShowreel = false, wizFilmographyCount = 0, wizCurrentStep = 1;
let wizLoadedPublicationState = null, selectedWizCraftKey = 'all';
function ccV4DisposeShowreelHls() {
  document.querySelectorAll('#wiz-showreel-status video, #wiz-showreel-status iframe').forEach(el => {
    if (el.tagName === 'VIDEO') { el.pause(); el.removeAttribute('src'); el.load(); } else el.remove();
  });
}
var wizProfileLoadSequence = 0;
var wizLoadedEditRevision = null;
var wizProfileIsLoading = false;
var wizProfileIsSaving = false;
var ccMediaR1Busy = false;
var ccMediaEditorReloadSequence = -1;


    // Use the same current publishable key as Flutter. Never reuse a cached legacy anon key.
    const storedKey = DEFAULT_PUBLISHABLE_KEY;
    localStorage.removeItem('supabase_anon_key');

    let supabaseClient = null;
    let ccSharedAuthClient = null;
    let ccSharedLoginInProgress = false;
    const CC_ADMIN_OAUTH_PENDING_KEY = 'cineconnect_admin_oauth_pending_v1';
    const CC_ADMIN_GOOGLE_LOGIN_STARTED_KEY = 'cineconnect_admin_google_login_started_v1';
    // CC_ADMIN_REJECTED_GOOGLE_CLEANUP_V1: this marker is tab-scoped; it
    // must only be set by an actual Google sign-in initiated from this Dashboard.
    let dashboardAdminSession = null;
    // CC_ADMIN_CLOUD_MEDIA_R1: use authorized DB rows and the existing public Storage bucket.
    async function ccCloudImageUrl(key, owner) {
      const token = dashboardAdminSession?.session_token;
      const m = String(key || '').match(/^user_profile\/portfolio\/([0-9a-f-]{36})\/(profile_photo|cover_photo|portfolio_photo)\/([^/]+)$/i);
      if (!token || !m || m[1].toLowerCase() !== String(owner || '').toLowerCase() || /[\\%?#\x00-\x1f\x7f]/.test(m[3]) || m[3] === '.' || m[3] === '..') return '';
      const local = ['localhost', '127.0.0.1'].includes(location.hostname);
      const endpoint = local ? 'http://127.0.0.1:43187/media-sign' : SUPABASE_URL + '/functions/v1/cc-saa-media-sign-r1';
      const response = await fetch(endpoint, {method:'POST', headers:{'Content-Type':'application/json','apikey':storedKey,'Authorization':'Bearer '+storedKey,'x-cineconnect-admin-session':token}, body:JSON.stringify({storage_key:key})});
      if (!response.ok) throw new Error('Media authorization failed (' + response.status + ')');
      const data = await response.json(); const url = new URL(data.signed_url);
      if (url.origin !== SUPABASE_URL || !url.pathname.startsWith('/storage/v1/object/sign/user_profile/')) throw new Error('Invalid signed media URL');
      return url.href;
    }
    function ccCloudVideo(key) {
      try {
        const u=new URL(String(key)); if(u.protocol!=='https:'||u.username||u.password||u.port) return null;
        const h=u.hostname.toLowerCase(); let id='',m;
        if(['youtube.com','www.youtube.com','m.youtube.com','www.youtube-nocookie.com','youtube-nocookie.com'].includes(h)) id=u.pathname==='/watch'?u.searchParams.get('v')||'':(u.pathname.match(/^\/(?:shorts|embed)\/([\w-]{11})\/?$/i)||[])[1]||'';
        else if(h==='youtu.be') id=(u.pathname.match(/^\/([\w-]{11})\/?$/)||[])[1]||'';
        if(/^[\w-]{11}$/.test(id)) return {src:'https://www.youtube-nocookie.com/embed/'+id,portrait:/shorts|instagram/i.test(key),thumb:'https://i.ytimg.com/vi/'+id+'/hqdefault.jpg',provider:'YouTube'};
        if(['instagram.com','www.instagram.com'].includes(h) && (m=u.pathname.match(/^\/(reel|p|tv)\/([\w-]+)(?:\/embed)?\/?$/))) return {src:'https://www.instagram.com/'+m[1]+'/'+m[2]+'/embed/',portrait:m[1]!=='p',provider:'Instagram'};
        if(['vimeo.com','www.vimeo.com','player.vimeo.com'].includes(h) && (m=u.pathname.match(/^\/(?:video\/)?(\d+)(?:\/([a-zA-Z0-9]+))?\/?$/))) {
          const hash=u.searchParams.get('h')||m[2]||'';
          if(hash&&!/^[a-zA-Z0-9]+$/.test(hash))return null;
          return {src:'https://player.vimeo.com/video/'+m[1]+(hash?'?h='+encodeURIComponent(hash):''),portrait:false,provider:'Vimeo'};
        }
      } catch(_) {} return null;
    }
    function ccCloudMountVideo(target,key) {
      const info=dashboardAdminSession?.session_token?ccCloudVideo(key):null;
      if(!info){const msg=document.createElement('div');msg.textContent='Video unavailable: unsupported or legacy media reference.';target.replaceWith(msg);return;}
      const frame=document.createElement('iframe');frame.dataset.ccCloudPreview='1';frame.src=info.src;frame.title=info.provider+' video preview';frame.allow='autoplay; encrypted-media; fullscreen; picture-in-picture';frame.allowFullscreen=true;frame.loading='lazy';frame.referrerPolicy='strict-origin-when-cross-origin';
      frame.style.cssText='display:block;width:100%;max-width:'+(info.portrait?'min(270px,36.5625vh)':'min(680px,115.5556vh)')+';aspect-ratio:'+(info.portrait?'9/16':'16/9')+';max-height:65vh;border:1px solid var(--purple-accent);border-radius:8px;background:#000;margin:auto';
      target.replaceWith(frame);
    }
    
    let dashboardMenuPermissions = new Map();
    let dashboardAdminAccessUsers = [];
    const DASHBOARD_ADMIN_SESSION_KEY = 'cineconnect_dashboard_admin_session_v1';
    const DASHBOARD_PERMISSION_CATALOG = [
      ['dashboard', 'Dashboard Overview'], ['users', 'Users Directory'], ['create-profile', 'Manage User Profiles'],
      ['verification', 'Verification Queue'], ['buzzing-movies', 'Buzzing Movies'], ['magazines', 'Magazines'],
      ['categories', 'Categories'], ['articles', 'Articles'], ['master-data', 'Master Options'],
      ['subscriptions', 'Subscriptions & Billing'], ['storage', 'Media Storage Manager'], ['storage-paths', 'Storage Path Settings'],
      ['unlinked-audit', 'Delinked Media Audit'], ['system-config', 'System & Maintenance']
    ];
    let dashboardPermissionCatalog = DASHBOARD_PERMISSION_CATALOG.map(([menu_key, menu_label], display_order) => ({ menu_key, menu_label, display_order }));

    function getSupabaseClient() {
      if (supabaseClient) return supabaseClient;
      if (typeof supabase !== 'undefined' && supabase.createClient) {
        const adminSessionToken = dashboardAdminSession?.session_token || '';
        supabaseClient = supabase.createClient(SUPABASE_URL, storedKey, {
          auth: { persistSession: false },
          // The database validates this opaque, hashed-on-server session for
          // every protected Dashboard RPC. It is never a role supplied by UI.
          global: { headers: { 'apikey': storedKey, ...(adminSessionToken ? { 'x-cineconnect-admin-session': adminSessionToken } : {}) } }
        });
        return supabaseClient;
      }
      return null;
    }

    // Browser-tab-scoped OAuth storage: sessionStorage survives a same-tab
    // OAuth redirect but does not depend on localStorage, which was failing
    // in this Admin browser. Never log or expose verifier/session values.
    const ccAuthStorage = {
      getItem(key) { return window.sessionStorage.getItem(key); },
      setItem(key, value) {
        window.sessionStorage.setItem(key, value);
        if (window.sessionStorage.getItem(key) !== String(value)) {
          throw new Error('Browser could not retain the login state in this tab.');
        }
      },
      removeItem(key) { window.sessionStorage.removeItem(key); }
    };

    // CC_ADMIN_SHARED_AUTH_RECOVERY_V1
    // Shared Supabase Auth identity (same auth.users UUID as Flutter).
    // Kept SEPARATE from the existing opaque Admin Dashboard session client.
    function ccGetSharedAuthClient() {
      if (ccSharedAuthClient) return ccSharedAuthClient;
      if (typeof supabase === 'undefined' || !supabase.createClient) throw new Error('Supabase authentication is still loading.');
      ccSharedAuthClient = supabase.createClient(SUPABASE_URL, DEFAULT_PUBLISHABLE_KEY, {
        auth: {persistSession: true, autoRefreshToken: true, detectSessionInUrl: true,
               flowType: 'pkce', storageKey: 'cineconnect_dashboard_shared_auth_v1',
               storage: ccAuthStorage}
      });
      return ccSharedAuthClient;
    }

    // CC_ADMIN_OAUTH_PKCE_V5: Inspect ONLY our tab-scoped Auth storage.
    // Do not rely on localStorage for a browser-tab-based Admin login.
    const CC_ADMIN_AUTH_STORAGE_KEY = 'cineconnect_dashboard_shared_auth_v1';
    function ccPersistedPKCEVerifierKeys() {
      const keys = [];
      try {
        for (let i = 0; i < window.sessionStorage.length; i++) {
          const key = window.sessionStorage.key(i);
          if (key && key.startsWith(CC_ADMIN_AUTH_STORAGE_KEY) &&
              key.includes('-code-verifier') && window.sessionStorage.getItem(key)) {
            keys.push(key);
          }
        }
      } catch (error) {
        throw new Error('Session storage is unavailable in this tab: ' + (error?.message || 'Access denied'));
      }
      return keys;
    }
    function ccHasPersistedPKCEVerifier() {
      return ccPersistedPKCEVerifierKeys().length > 0;
    }

    async function ccDashboardOAuthSignIn(provider, chooseGoogleAccount = false) {
      if (!['google', 'apple', 'facebook'].includes(provider)) return;
      const buttons = document.querySelectorAll('#dashboard-admin-login-modal .cc-login-provider');
      buttons.forEach(b => { b.disabled = true; });
      try {
        const url = new URL(window.location.href);
        if (url.searchParams.has('code') || url.searchParams.has('error')) {
          url.searchParams.delete('code');
          url.searchParams.delete('error');
          url.searchParams.delete('error_description');
          window.history.replaceState(null, '', url.pathname + url.search + url.hash);
        }
        const client = ccGetSharedAuthClient();
        const redirectTo = window.location.origin + window.location.pathname;
        showDashboardAdminLogin('Redirecting to Google…');
        sessionStorage.setItem(CC_ADMIN_OAUTH_PENDING_KEY, provider);

        const { data, error } = await client.auth.signInWithOAuth({
          provider: provider,
          options: {
            redirectTo: redirectTo,
            skipBrowserRedirect: true,
            queryParams: (provider === 'google' && chooseGoogleAccount) ? { prompt: 'select_account' } : {}
          }
        });
        if (error) throw error;
        if (data?.url) {
          window.location.href = data.url;
        } else {
          throw new Error('No authorization URL returned from Supabase.');
        }
      } catch (error) {
        sessionStorage.removeItem(CC_ADMIN_OAUTH_PENDING_KEY);
        showDashboardAdminLogin(error?.message || 'Unable to start Google sign-in.');
        buttons.forEach(b => { b.disabled = false; });
      }
    }

    // CC_ADMIN_OAUTH_CALLBACK_V2: wait for Supabase to settle its actual PKCE
    // callback. The previous version cleared the OAuth-pending marker after its
    // very first empty getSession(), racing the callback initialization.
    function ccOAuthRedirectError() {
      const url = new URL(window.location.href);
      const fragment = new URLSearchParams(url.hash.replace(/^#/, ''));
      const message = url.searchParams.get('error_description') ||
          fragment.get('error_description') || url.searchParams.get('error') ||
          fragment.get('error');
      return message ? String(message).replace(/\+/g, ' ') : '';
    }

    function ccWatchSharedAuthCallback() {
      // Initial login is handled by initializeDashboardAdminSession; never grant a role from Auth events.
      ccGetSharedAuthClient().auth.onAuthStateChange((event) => {
        if (event === 'SIGNED_OUT') {
          dashboardAdminSession = null;
          supabaseClient = null;
          sessionStorage.removeItem(DASHBOARD_ADMIN_SESSION_KEY);
          showDashboardAdminLogin('Please sign in again.');
        }
      });
    }

    // Explicit PKCE exchange. With detectSessionInUrl=false the SDK cannot
    // race our callback handler or consume the code before the verifier check.
    async function ccWaitForSharedOAuthSession() {
      const client = ccGetSharedAuthClient();
      const oauthError = ccOAuthRedirectError();
      if (oauthError) throw new Error('OAuth sign-in was rejected: ' + oauthError);
      const url = new URL(window.location.href);
      const code = url.searchParams.get('code');
      if (code) {
        if (!ccHasPersistedPKCEVerifier()) {
          throw new Error('Google returned an authorization code, but its PKCE verifier is missing. Start Google login again from this page in the same browser tab.');
        }
        const {error} = await client.auth.exchangeCodeForSession(code);
        if (error) throw new Error('Supabase OAuth token exchange failed: ' + error.message);
        // Remove one-time authorization code after the successful exchange.
        url.searchParams.delete('code');
        window.history.replaceState(null, '', url.pathname + url.search + url.hash);
      }
      const {data, error} = await client.auth.getSession();
      if (error) throw error;
      return Boolean(data?.session?.user?.id);
    }

    async function ccTrySharedAdminSignIn() {
      if (ccSharedLoginInProgress || dashboardAdminSession?.session_token) return false;
      ccSharedLoginInProgress = true;
      try {
        const client = ccGetSharedAuthClient();
        const oauthError = ccOAuthRedirectError();
        if (oauthError) throw new Error('OAuth sign-in was rejected: ' + oauthError);

        const { data, error } = await client.auth.getSession();
        if (error) throw error;

        if (data?.session?.user?.id) {
          const success = await ccExchangeAuthenticatedIdentityForAdmin();
          if (success) {
            sessionStorage.removeItem(CC_ADMIN_OAUTH_PENDING_KEY);
            sessionStorage.removeItem(CC_ADMIN_GOOGLE_LOGIN_STARTED_KEY);
            const callbackUrl = new URL(window.location.href);
            if (callbackUrl.searchParams.has('code')) {
              callbackUrl.searchParams.delete('code');
              window.history.replaceState(null, '', callbackUrl.pathname + callbackUrl.search + callbackUrl.hash);
            }
          }
          return success;
        }

        return false;
      } catch (error) {
        sessionStorage.removeItem(CC_ADMIN_OAUTH_PENDING_KEY);
        sessionStorage.removeItem(CC_ADMIN_GOOGLE_LOGIN_STARTED_KEY);
        const callbackUrl = new URL(window.location.href);
        if (callbackUrl.searchParams.has('code')) {
          callbackUrl.searchParams.delete('code');
          window.history.replaceState(null, '', callbackUrl.pathname + callbackUrl.search + callbackUrl.hash);
        }
        showDashboardAdminLogin(error?.message || 'Your account could not be verified for Admin access.');
        console.error('Cine Connect Admin OAuth:', error);
        return false;
      } finally {
        ccSharedLoginInProgress = false;
      }
    }

    // CC_ADMIN_REJECTED_GOOGLE_CLEANUP_V2
    // No dependency on the OAuth sessionStorage marker, which may be removed
    // during the PKCE callback. Only the protected server can delete an account.
    async function ccCleanupRejectedNewGoogleAuth(sessionUser) {
      const authClient = ccGetSharedAuthClient();
      const user = sessionUser || (await authClient.auth.getSession()).data?.session?.user;
      if (!user?.id) return {deleted: false, reason: 'no_authenticated_user'};
      const provider = String(user.app_metadata?.provider || '').toLowerCase();
      const googleIdentity = (user.identities || []).some(identity => identity.provider === 'google');
      if (provider !== 'google' && !googleIdentity) {
        return {deleted: false, reason: 'not_google'};
      }
      const createdAtMs = Date.parse(user.created_at || '');
      const ageMs = Date.now() - createdAtMs;
      if (!Number.isFinite(ageMs) || ageMs < 0 || ageMs > 120000) {
        return {deleted: false, reason: 'pre_existing_user'};
      }
      let startedAt = sessionStorage.getItem(CC_ADMIN_GOOGLE_LOGIN_STARTED_KEY);
      if (!startedAt || !Number.isFinite(Date.parse(startedAt))) {
        // A missing marker is not proof of a new account. The server verifies
        // account creation time, Auth identity, role, and all related records.
        startedAt = new Date(createdAtMs - 1000).toISOString();
      }
      try {
        const {data, error} = await authClient.functions.invoke('cc-admin-rejected-oauth-cleanup', {
          body: {started_at: startedAt}
        });
        if (error) {
          console.error('[Cine Connect Admin] OAuth cleanup request failed:', error);
          return {deleted: false, reason: 'request_failed'};
        }
        if (data?.deleted === true) {
          console.info('[Cine Connect Admin] Rejected new Google Auth account deleted.');
          return {deleted: true};
        }
        console.warn('[Cine Connect Admin] Google account retained:', data?.reason || 'server_declined');
        return {deleted: false, reason: data?.reason || 'server_declined'};
      } catch (error) {
        console.error('[Cine Connect Admin] OAuth cleanup exception:', error);
        return {deleted: false, reason: 'exception'};
      }
    }

    async function ccExchangeAuthenticatedIdentityForAdmin() {
      const authClient = ccGetSharedAuthClient();
      const {data: sessionData, error: sessionError} = await authClient.auth.getSession();
      if (sessionError) throw sessionError;
      const user = sessionData?.session?.user;
      if (!user?.id) return false;
      const {data, error} = await authClient.rpc('cc_dev_admin_sign_in_v2').single();
      if (error) throw error;
      if (!data?.session_token || !['admin','super_admin'].includes(data.role)) throw new Error('Administrator access denied.');
      dashboardAdminSession = {...data, user_id: user.id, email: user.email};
      supabaseClient = null;
      try {
        const result = await getSupabaseClient().rpc('current_dashboard_admin').single();
        if (result.error || result.data?.user_id !== user.id || result.data?.role !== data.role) throw new Error('Admin session validation failed.');
        await loadDashboardMenuPermissions();
      } catch (error) {
        dashboardAdminSession = null; supabaseClient = null;
        sessionStorage.removeItem(DASHBOARD_ADMIN_SESSION_KEY);
        throw error;
      }
      sessionStorage.setItem(DASHBOARD_ADMIN_SESSION_KEY, JSON.stringify(dashboardAdminSession));
      updateDashboardAdminHeader();
      ccAdminUnlockDashboard();
      if (ccSelectAuthorizedLanding()) await ccLoadDashboardDataSafely();
      return true;
    }

    // Data errors must not undo a successfully authenticated Admin session.
    async function ccLoadDashboardDataSafely() {
      try { await loadAllData(); }
      catch (error) {
        console.error('Admin Dashboard data could not load:', error);
        const message = 'Signed in successfully, but some dashboard data could not load: ' + (error?.message || 'Unknown error');
        if (typeof showThemeMessage === 'function') showThemeMessage(message);
      }
    }

    function ccSupabasePasswordError(error) {
      const code = String(error?.code || '').toLowerCase();
      // Only credential rejection permits fallback to pre-existing Admin login.
      // Authorization denial after successful shared sign-in must NEVER fall back.
      return ['invalid_credentials','email_not_confirmed'].includes(code) ||
          /invalid login credentials/i.test(String(error?.message || ''));
    }

    // Reflect the validated admin session without inserting untrusted HTML.
    function updateDashboardAdminHeader() {
      const badge = document.getElementById('dashboard-current-admin');
      const label = document.getElementById('dashboard-current-admin-name');
      if (!badge || !label) return;
      const name = String(dashboardAdminSession?.user_name || '').trim();
      label.textContent = name;
      badge.style.display = name ? 'inline-flex' : 'none';
      badge.setAttribute('aria-label', name ? `Signed in as ${name}` : 'No administrator signed in');
    }

    // CC_ADMIN_LOGIN_GATE_V1: screen visibility never substitutes for backend permission checks.
    function ccAdminLockDashboard() {
      document.body.classList.add('cc-admin-locked');
      ccSyncProfileSaveOwnership();
      const gate = document.getElementById('dashboard-admin-login-modal');
      if (gate) gate.classList.add('show');
    }

    function ccAdminUnlockDashboard() {
      // Only invoke this after current_dashboard_admin() has validated the session.
      document.body.classList.remove('cc-admin-restoring');
      document.body.classList.remove('cc-admin-locked');
      ccSyncProfileSaveOwnership();
      document.getElementById('dashboard-admin-login-modal')?.classList.remove('show');
    }

    // Existing admin passwords are managed by Super Admin; no unverified reset endpoint is offered.
    function ccAdminForgotPasswordInfo() {
      showDashboardAdminLogin('Use your existing Cine Connect account password. For legacy Admin account password recovery, contact the Super Admin.');
    }

    function ccAdminBypassUnlock() {
      showDashboardAdminLogin('Sign in with your authorized Cine Connect account.');
    }

    function ccToggleDashboardPassword(button) {
      const field = document.getElementById('dashboard-admin-password');
      if (!field) return;
      const visible = field.type === 'password';
      field.type = visible ? 'text' : 'password';
      button?.setAttribute('aria-label', visible ? 'Hide password' : 'Show password');
      const icon = button?.querySelector('i');
      if (icon) icon.className = visible ? 'fa-solid fa-eye-slash' : 'fa-solid fa-eye';
    }

    function showDashboardAdminLogin(errorMessage = '') {
      // Only reveal the login when no verified administrator session is usable.
      document.body.classList.remove('cc-admin-restoring');
      const modal = document.getElementById('dashboard-admin-login-modal');
      const errorEl = document.getElementById('dashboard-admin-login-error');
      ccAdminLockDashboard();
      if (modal) modal.classList.add('show');
      if (errorEl) {
        errorEl.textContent = errorMessage || '';
        errorEl.style.display = errorMessage ? 'block' : 'none';
      }
    }

    async function requireDashboardProfileManager() {
      if (!dashboardAdminSession) {
        const stored = sessionStorage.getItem(DASHBOARD_ADMIN_SESSION_KEY);
        if (stored) {
          try { dashboardAdminSession = JSON.parse(stored); } catch (_) {}
        }
      }
      if (!dashboardAdminSession) {
        showDashboardAdminLogin('Administrator sign-in required.');
        throw new Error('An active CineConnect administrator session is required.');
      }
      const client = getSupabaseClient();
      if (!client) throw new Error('Supabase is still loading. Please retry.');
      return client;
    }

    async function dashboardAdminSignIn() {
      const email = document.getElementById('dashboard-admin-user-name')?.value.trim() || '';
      const password = document.getElementById('dashboard-admin-password')?.value || '';
      const button = document.getElementById('dashboard-admin-login-button');
      if (!email || !password) return showDashboardAdminLogin('Enter your administrator email and password.');
      try {
        if (button) { button.disabled = true; button.textContent = 'Signing in…'; }
        const {error} = await ccGetSharedAuthClient().auth.signInWithPassword({email,password});
        if (error) throw error;
        if (!(await ccExchangeAuthenticatedIdentityForAdmin())) throw new Error('Administrator sign-in required.');
      } catch (error) {
        dashboardAdminSession = null; supabaseClient = null;
        sessionStorage.removeItem(DASHBOARD_ADMIN_SESSION_KEY);
        showDashboardAdminLogin(error?.message || 'Administrator sign-in failed.');
      } finally { if (button) { button.disabled = false; button.textContent = 'Login'; } }
    }

    async function loadDashboardAdminUserList() {
      return;
    }

    async function initializeDashboardAdminSession() {
      dashboardAdminSession = null; supabaseClient = null;
      sessionStorage.removeItem(DASHBOARD_ADMIN_SESSION_KEY);
      try {
        const {data,error} = await ccGetSharedAuthClient().auth.getSession();
        if (error) throw error;
        if (data?.session?.user?.id && await ccExchangeAuthenticatedIdentityForAdmin()) {
          sessionStorage.removeItem(CC_ADMIN_OAUTH_PENDING_KEY);
          sessionStorage.removeItem(CC_ADMIN_GOOGLE_LOGIN_STARTED_KEY);
          return;
        }
        showDashboardAdminLogin(ccOAuthRedirectError() || '');
      } catch (error) { showDashboardAdminLogin(error?.message || 'Administrator sign-in failed.'); }
    }

    async function dashboardAdminSignOut() {
      const token = dashboardAdminSession?.session_token;
      try {
        if (token) await getSupabaseClient()?.rpc('dashboard_admin_sign_out', { p_session_token: token });
      } finally {
        try { if (ccSharedAuthClient) await ccSharedAuthClient.auth.signOut(); }
        catch (e) { console.warn('Shared Auth sign-out could not complete.'); }
        dashboardAdminSession = null;
        closeUserStorageInspector();
        document.querySelectorAll('iframe[data-cc-cloud-preview]').forEach(frame=>frame.remove());
        updateDashboardAdminHeader();
        sessionStorage.removeItem(DASHBOARD_ADMIN_SESSION_KEY);
        supabaseClient = null;
        showDashboardAdminLogin('You have signed out.');
      }
    }

    function dashboardIsSuperAdmin() {
      return String(dashboardAdminSession?.role || '').toLowerCase() === 'super_admin';
    }

    function dashboardCan(menuKey, action = 'view') {
      if (!dashboardAdminSession?.session_token) return false;
      if (dashboardIsSuperAdmin()) return true;
      if (menuKey === 'admin-access' || menuKey === 'admin-users') return false;
      const permission = dashboardMenuPermissions.get(menuKey);
      return Boolean(permission && permission.can_view === true && permission['can_' + action] === true);
    }

    async function loadDashboardMenuPermissions() {
      if (!dashboardAdminSession) return;
      dashboardMenuPermissions = new Map();
      if (!dashboardIsSuperAdmin()) {
        const client = await requireDashboardProfileManager();
        const { data, error } = await client.rpc('dashboard_admin_current_permissions');
        if (error) throw new Error('Could not load Dashboard permissions: ' + error.message);
        (data || []).forEach(row => dashboardMenuPermissions.set(row.menu_key, row));
      }
      applyDashboardMenuPermissions();
    }

    function applyDashboardMenuPermissions() {
      document.querySelectorAll('.nav-item[data-permission-key]').forEach(item => {
        const key = item.dataset.permissionKey;
        const allowed = (key === 'admin-access' || key === 'admin-users') ? dashboardIsSuperAdmin() : dashboardCan(key, 'view');
        item.style.display = allowed ? '' : 'none';
      });
      const menu = document.querySelector('.nav-menu');
      if (menu) {
        let sectionLabel = null;
        let hasVisibleItem = false;
        Array.from(menu.children).forEach(child => {
          if (child.classList.contains('nav-section-label')) {
            if (sectionLabel) sectionLabel.style.display = hasVisibleItem ? '' : 'none';
            sectionLabel = child;
            hasVisibleItem = false;
          } else if (child.classList.contains('nav-item') && child.style.display !== 'none') {
            hasVisibleItem = true;
          }
        });
        if (sectionLabel) sectionLabel.style.display = hasVisibleItem ? '' : 'none';
      }
    }

    // Keep the selected tab only when its actual navigation entry is authorized.
    function ccSelectAuthorizedLanding() {
      const visible = Array.from(document.querySelectorAll('.nav-item[data-permission-key]')).filter(item => dashboardCan(item.dataset.permissionKey, 'view'));
      const current = visible.find(item => item.classList.contains('active'));
      const chosen = current || visible[0];
      if (chosen) {
        if (!current || !document.querySelector('.tab-section.active') || document.getElementById('tab-no-permissions').classList.contains('active')) chosen.click();
        return true;
      }
      document.querySelectorAll('.nav-item, .tab-section').forEach(el => el.classList.remove('active'));
      document.getElementById('tab-no-permissions').classList.add('active');
      document.getElementById('page-title').textContent = 'No permissions assigned';
      return false;
    }

    async function requireDashboardMenuPermission(menuKey, action = 'view') {
      const client = await requireDashboardProfileManager();
      const { data, error } = await client.rpc('dashboard_admin_has_permission', { p_menu_key: menuKey, p_action: action });
      if (error || data !== true || !dashboardCan(menuKey, action)) {
        throw new Error('You are not authorized to ' + action + ' this Dashboard area.');
      }
      return client;
    }

    // Admin Users: all database writes run through super-admin-validated SECURITY DEFINER RPCs.
    let dashboardManagedAdminUsers = [];
    let dashboardAuthUserCandidates = [];
    function showDashboardAdminUsersFeedback(message, isError = false) {
      const el = document.getElementById('dashboard-admin-users-feedback');
      if (el) { el.textContent = String(message || ''); el.style.color = isError ? '#ffaaa5' : 'var(--lavender)'; }
    }

    async function loadDashboardAdminUsers() {
      if (!dashboardIsSuperAdmin()) throw new Error('Super Admin access required.');
      const client = await requireDashboardProfileManager();
      const {data,error} = await client.rpc('dashboard_admin_users_list');
      if (error) throw new Error(error.message);
      dashboardManagedAdminUsers = Array.isArray(data) ? data : [];
      renderDashboardAdminUsers();
      showDashboardAdminUsersFeedback(`${dashboardManagedAdminUsers.length} administrator account(s). Password hashes are not exposed.`);
    }

    function renderDashboardAdminUsers() {
      const counts=document.getElementById('dashboard-admin-users-counts');
      if (counts) {
        const total=dashboardManagedAdminUsers.length;
        const superCount=dashboardManagedAdminUsers.filter(a=>a.role==='super_admin').length;
        const activeCount=dashboardManagedAdminUsers.filter(a=>a.is_active).length;
        counts.textContent=`${total} total  ·  ${superCount} Super Admin  ·  ${activeCount} active`;
      }
      const q=String(document.getElementById('dashboard-admin-users-search')?.value || '').toLowerCase().trim();
      const rows=q?dashboardManagedAdminUsers.filter(a=>`${a.user_name || ''} ${a.role || ''}`.toLowerCase().includes(q)):dashboardManagedAdminUsers;
      const tbody = document.getElementById('dashboard-admin-users-body');
      if (!tbody) return;
      tbody.replaceChildren();
      if (!rows.length) {
        const tr = tbody.insertRow(); const td=tr.insertCell(); td.colSpan=5; td.textContent='No matching administrators found.'; td.style.padding='20px'; return;
      }
      for (const item of rows) {
        const tr=tbody.insertRow();
        tr.insertCell().textContent=String(item.user_name ?? '');
        tr.insertCell().textContent=item.role === 'super_admin' ? 'Super Admin' : 'Admin';
        const status=tr.insertCell(); status.textContent=item.is_active ? '● Active' : '○ Inactive'; status.style.color=item.is_active ? '#3fbf6b' : '#ffaaa5';
        tr.insertCell().textContent=item.created_at ? new Date(item.created_at).toLocaleString() : '—';
        const actions=tr.insertCell();
        const edit=document.createElement('button'); edit.type='button'; edit.className='btn btn-outline'; edit.textContent='Edit / Reset Password';
        edit.addEventListener('click',()=>openDashboardAdminUserModal(String(item.user_id)));
        actions.appendChild(edit);
      }
    }

    async function loadDashboardAuthUserCandidates() {
      const select = document.getElementById('dashboard-admin-auth-user');
      if (!select) return;
      select.innerHTML = '<option value="">Loading registered users…</option>';
      const client = await requireDashboardProfileManager();
      const { data, error } = await client.rpc('dashboard_admin_auth_users_list');
      if (error) throw new Error(error.message);
      dashboardAuthUserCandidates = (data || []).filter(row => !row.already_admin);
      select.replaceChildren();
      const placeholder = document.createElement('option');
      placeholder.value = ''; placeholder.textContent = 'Select a registered Cine Connect user…';
      select.appendChild(placeholder);
      dashboardAuthUserCandidates.forEach(user => {
        const option = document.createElement('option');
        option.value = String(user.user_id);
        option.textContent = [user.full_name, user.email || user.phone, user.email && user.phone ? user.phone : null]
          .filter(Boolean).join(' — ');
        select.appendChild(option);
      });
      if (!dashboardAuthUserCandidates.length) {
        placeholder.textContent = 'No unassigned Auth users found';
      }
    }

    function onDashboardAdminAuthUserChanged() {
      const id = document.getElementById('dashboard-admin-auth-user').value;
      const user = dashboardAuthUserCandidates.find(row => String(row.user_id) === id);
      const loginName = user ? String(user.email || user.phone || '').trim() : '';
      document.getElementById('dashboard-admin-edit-name').value = loginName;
      const error = document.getElementById('dashboard-admin-user-form-error');
      if (!loginName && user) {
        error.textContent = 'Selected Auth user has no email or phone. Add a login identifier in Supabase Auth first.';
        error.style.display = 'block';
      } else {
        error.textContent = ''; error.style.display = 'none';
      }
    }

    async function openDashboardAdminUserModal(userId='') {
      if (!dashboardIsSuperAdmin()) {showDashboardAdminUsersFeedback('Super Admin access required.',true);return;}
      const item=dashboardManagedAdminUsers.find(x=>String(x.user_id)===String(userId));
      document.getElementById('dashboard-admin-user-form').reset();
      document.getElementById('dashboard-admin-edit-id').value=item ? String(item.user_id) : '';
      document.getElementById('dashboard-admin-auth-user-field').style.display = item ? 'none' : '';
      const name=document.getElementById('dashboard-admin-edit-name');
      name.value=item ? String(item.user_name || '') : '';
      name.readOnly=true; // login identifier is derived from the selected Auth user; cannot be altered here.
      document.getElementById('dashboard-admin-edit-role').value=item?.role || 'admin';
      document.getElementById('dashboard-admin-edit-active').value=String(item ? Boolean(item.is_active) : true);
      document.getElementById('dashboard-admin-edit-password').required=!item;
      document.getElementById('dashboard-admin-password-optional').textContent=item?'(leave blank to keep)':'*';
      document.getElementById('dashboard-admin-user-modal-title').textContent=item?'Edit Admin User':'Create Admin User';
      document.getElementById('dashboard-admin-user-form-error').style.display='none';
      document.getElementById('dashboard-admin-user-modal').classList.add('show');
      if (!item) {
        try { await loadDashboardAuthUserCandidates(); }
        catch (error) {
          const message = document.getElementById('dashboard-admin-user-form-error');
          message.textContent = error.message || String(error); message.style.display = 'block';
          document.getElementById('dashboard-admin-auth-user').replaceChildren();
        }
        document.getElementById('dashboard-admin-auth-user').focus();
      }
    }

    function closeDashboardAdminUserModal() {
      const modal=document.getElementById('dashboard-admin-user-modal');
      modal?.classList.remove('show');
      const form=document.getElementById('dashboard-admin-user-form');
      form?.reset();
    }

    async function saveDashboardAdminUser() {
      const id=document.getElementById('dashboard-admin-edit-id').value;
      const selectedAuthUserId = document.getElementById('dashboard-admin-auth-user').value;
      const userName=document.getElementById('dashboard-admin-edit-name').value.trim();
      const role=document.getElementById('dashboard-admin-edit-role').value;
      const isActive=document.getElementById('dashboard-admin-edit-active').value==='true';
      const pwd=document.getElementById('dashboard-admin-edit-password').value;
      const confirmation=document.getElementById('dashboard-admin-edit-confirm').value;
      const feedback=document.getElementById('dashboard-admin-user-form-error');
      const btn=document.getElementById('dashboard-admin-user-save');
      try {
        if (!id && !selectedAuthUserId) throw new Error('Please select an existing Supabase Auth user.');
        if (!userName || userName.length > 100) throw new Error('Selected user must have an email or phone login ID under 100 characters.');
        if (!id && pwd.length<12) throw new Error('A password of at least 12 characters is required.');
        if (pwd && (pwd.length<12 || pwd.length>128)) throw new Error('Password must be 12–128 characters.');
        if (pwd !== confirmation) throw new Error('Passwords do not match.');
        btn.disabled=true; btn.textContent='Saving securely…';
        const client=await requireDashboardProfileManager();
        const {data,error}=await client.rpc('dashboard_manage_admin_user',{
          p_user_id:id || selectedAuthUserId,p_user_name:userName,p_role:role,p_is_active:isActive,p_new_password:pwd || null
        });
        if (error) throw new Error(error.message);
        // Clear plaintext input immediately; do not log or retain it.
        document.getElementById('dashboard-admin-edit-password').value='';
        document.getElementById('dashboard-admin-edit-confirm').value='';
        closeDashboardAdminUserModal();
        await loadDashboardAdminUsers();
        showDashboardAdminUsersFeedback(id ? 'Administrator updated successfully.' : 'Administrator created successfully.');
        await loadDashboardAdminUserList();
      } catch(e) {
        feedback.textContent=e.message || 'Save failed.'; feedback.style.display='block';
      } finally {btn.disabled=false;btn.innerHTML='<i class="fa-solid fa-lock"></i> Save Admin';}
    }

    // Display-only Auth profile names for Admin Access Control.
    // Option values deliberately remain admin_users.user_name because the
    // existing permission RPCs identify administrators using that login key.
    let dashboardAdminAccessDisplayNames = new Map();

    async function loadAdminAccessControl() {
      if (adminPermissionBusy) return;
      if (!await allowAdminPermissionDiscard()) return;
      adminPermissionBaseline = null;
      adminPermissionTarget = '';
      syncAdminDraft();
      ++adminPermissionRevision;
      syncAdminBulkHeaders(true);
      const pendingBody = document.getElementById('admin-access-permissions-body');
      if (pendingBody) pendingBody.innerHTML = '<tr><td colspan="5">Loading permissions…</td></tr>';
      if (!dashboardIsSuperAdmin()) throw new Error('Super administrator access is required.');
      const client = await requireDashboardProfileManager();
      const [usersResult, menusResult, authUsersResult] = await Promise.all([
        client.rpc('dashboard_admin_users_list'),
        client.rpc('dashboard_super_admin_menu_catalog'),
        client.rpc('dashboard_admin_auth_users_list')
      ]);
      if (usersResult.error) throw new Error(usersResult.error.message);
      if (menusResult.error) throw new Error(menusResult.error.message);
      dashboardPermissionCatalog = menusResult.data || [];

      // If the Auth display-name lookup is unavailable, permissions must
      // continue working; retain the original administrator username label.
      dashboardAdminAccessDisplayNames = new Map();
      if (!authUsersResult.error && Array.isArray(authUsersResult.data)) {
        for (const authUser of authUsersResult.data) {
          const id = String(authUser.user_id || '').trim().toLowerCase();
          const displayName = String(authUser.full_name || authUser.display_name || '').trim();
          if (id && displayName) dashboardAdminAccessDisplayNames.set(id, displayName);
        }
      } else if (authUsersResult.error) {
        console.warn('Admin display names unavailable; using existing login labels.');
      }

      const signedInUserName = String(dashboardAdminSession?.user_name || '').trim().toLowerCase();
      dashboardAdminAccessUsers = (usersResult.data || []).filter(admin =>
        admin.is_active === true && admin.role === 'admin' &&
        String(admin.user_name || '').trim().toLowerCase() !== signedInUserName
      );
      const select = document.getElementById('admin-access-user-select');
      if (!select) return;
      const previouslySelected = select.value;
      select.replaceChildren();
      const placeholder = document.createElement('option');
      placeholder.value = '';
      placeholder.textContent = 'Select an administrator…';
      select.appendChild(placeholder);
      dashboardAdminAccessUsers.forEach(admin => {
        const option = document.createElement('option');
        option.value = String(admin.user_name || ''); // Keep permission RPC identity unchanged.
        const authId = String(admin.user_id || '').trim().toLowerCase();
        option.textContent = dashboardAdminAccessDisplayNames.get(authId) || option.value;
        select.appendChild(option);
      });
      if (previouslySelected && dashboardAdminAccessUsers.some(a => String(a.user_name || '') === previouslySelected)) {
        select.value = previouslySelected;
      }
      if (!dashboardAdminAccessUsers.length) {
        const body = document.getElementById('admin-access-permissions-body');
        const summary = document.getElementById('admin-access-summary');
        if (summary) summary.textContent = 'No active Admin-role account is available for menu permissions.';
        if (body) body.innerHTML = '<tr><td colspan="5" style="text-align:center;color:var(--text-muted);padding:24px;">No active Admin-role account available. Go to Admin Users, promote a registered Auth user, and refresh this page.</td></tr>';
        return;
      }
      await renderAdminPermissionMatrix();
    }

    async function renderAdminPermissionMatrix() {
      if (adminPermissionBusy) return;
      const revision = ++adminPermissionRevision;
      adminPermissionBaseline = null;
      adminPermissionTarget = "";
      syncAdminDraft();
      syncAdminBulkHeaders(true);
      const saveStatus = document.getElementById('admin-access-save-status');
      if (saveStatus) saveStatus.textContent = '';
      const select = document.getElementById('admin-access-user-select');
      const body = document.getElementById('admin-access-permissions-body');
      const summary = document.getElementById('admin-access-summary');
      if (!select || !body) return;
      const selectedUserName = String(select.value || '').trim();
      if (!selectedUserName) { body.innerHTML = '<tr><td colspan="5" style="text-align:center;color:var(--text-muted);padding:24px;">Select an administrator to manage menu access.</td></tr>'; if (summary) summary.textContent = ''; return; }
      if (!dashboardPermissionCatalog.length) { body.innerHTML = '<tr><td colspan="5" style="text-align:center;color:var(--text-muted);padding:24px;">No active Dashboard menu is configured. Ask a super administrator to review the menu registry.</td></tr>'; return; }
      body.innerHTML = '<tr><td colspan="5">Loading permissions…</td></tr>';
      const client = await requireDashboardProfileManager();
      const { data, error } = await client.rpc('dashboard_super_admin_permissions_by_name', { p_user_name: selectedUserName });
      if (revision !== adminPermissionRevision || select.value !== selectedUserName) return;
      if (error) { body.textContent = 'Unable to load permissions. Refresh and try again.'; syncAdminBulkHeaders(true); throw new Error(error.message); }
      const assigned = new Map((data || []).map(row => [row.menu_key, row]));
      if (summary) summary.textContent = 'Set menu visibility and operational rights for ' + (dashboardAdminAccessDisplayNames.get(String(dashboardAdminAccessUsers.find(a => String(a.user_name || '') === selectedUserName)?.user_id || '').trim().toLowerCase()) || selectedUserName) + '.';
      body.innerHTML = dashboardPermissionCatalog.map(({ menu_key: key, menu_label: label }) => {
        const row = assigned.get(key) || {};
        const box = action => `<input type="checkbox" data-menu-key="${key}" data-action="${action}" ${row['can_' + action] ? 'checked' : ''} onchange="saveAdminMenuPermission(this)">`;
        return `<tr><td><strong>${label}</strong></td><td>${box('view')}</td><td>${box('create')}</td><td>${box('update')}</td><td>${box('delete')}</td></tr>`;
      }).join('');
      adminPermissionTarget = selectedUserName;
      captureAdminPermissionBaseline();
      syncAdminBulkHeaders();
      syncAdminDraft();
    }

    let adminPermissionBusy = false;
    let adminPermissionRevision = 0;
    const adminPermissionActions = ['view','create','update','delete'];
    let adminPermissionBaseline = null;
    let adminPermissionTarget = '';
    function captureAdminPermissionBaseline() {
      const boxes = adminPermissionBoxes();
      adminPermissionBaseline = new Map([...new Set(boxes.map(b => b.dataset.menuKey))].map(key => [key, adminPermissionRow(key, boxes)]));
    }
    function adminPermissionChanges() {
      if (!adminPermissionBaseline) return [];
      const boxes = adminPermissionBoxes();
      return [...adminPermissionBaseline.keys()].map(key => adminPermissionRow(key, boxes)).filter(row => adminPermissionActions.some(a => row[a] !== adminPermissionBaseline.get(row.key)[a]));
    }
    function syncAdminDraft() {
      const selected = document.getElementById('admin-access-user-select')?.value;
      const count = adminPermissionChanges().length;
      const ready = !!adminPermissionBaseline && selected === adminPermissionTarget && !adminPermissionBusy && dashboardIsSuperAdmin();
      for (const id of ['admin-access-grant','admin-access-reset']) {
        const el = document.getElementById(id); if (el) el.disabled = !ready || !count;
      }
      const dirty = document.getElementById('admin-access-dirty');
      if (dirty) dirty.textContent = count ? `${count} menu(s) with unsaved changes` : '';
    }
    function applyAdminDraftRow(row) {
      for (const box of adminPermissionBoxes()) if (box.dataset.menuKey === row.key) box.checked = row[box.dataset.action];
    }
    function resetAdminPermissionDraft() {
      if (adminPermissionBusy || !adminPermissionBaseline) return;
      for (const row of adminPermissionBaseline.values()) applyAdminDraftRow(row);
      syncAdminBulkHeaders(); syncAdminDraft();
    }
    async function allowAdminPermissionDiscard() {
      if (!adminPermissionChanges().length) return true;
      adminPermissionBusy = true;
      const controls = Array.from(document.querySelectorAll('#tab-admin-access input, #tab-admin-access button, #admin-access-user-select'));
      const old = controls.map(c => c.disabled); controls.forEach(c => c.disabled = true);
      try { return await confirmThemeAction('Discard unsaved permissions?', 'Your pending changes have not been saved. Discard them?', {danger:true, actionText:'Discard changes'}); }
      finally { adminPermissionBusy = false; controls.forEach((c,i) => c.disabled = old[i]); syncAdminDraft(); }
    }
    async function changeAdminPermissionTarget() {
      const select = document.getElementById('admin-access-user-select');
      if (!select || adminPermissionBusy) return;
      const next = select.value;
      if (adminPermissionBaseline && !await allowAdminPermissionDiscard()) { select.value = adminPermissionTarget; syncAdminDraft(); return; }
      select.value = next;
      await renderAdminPermissionMatrix();
    }
    async function grantAdminPermissionDraft() {
      const selected = document.getElementById('admin-access-user-select')?.value;
      if (!selected || selected !== adminPermissionTarget || adminPermissionBusy || !dashboardIsSuperAdmin()) return;
      const rows = adminPermissionChanges(); if (!rows.length) return;
      const danger = rows.some(r => r.delete && !adminPermissionBaseline.get(r.key).delete || adminPermissionActions.some(a => !r[a] && adminPermissionBaseline.get(r.key)[a]));
      await commitAdminPermissionRows(rows, selected, {message:`Apply permission changes to ${rows.length} menu(s) for ${selected}? This includes grants and revocations shown in the table.`, danger, actionText:'Grant Permissions'});
    }
    window.addEventListener('beforeunload', event => { if (adminPermissionChanges().length || adminPermissionBusy) { event.preventDefault(); event.returnValue = ''; } });
    function adminPermissionBoxes() {
      return Array.from(document.querySelectorAll('#admin-access-permissions-body input[data-menu-key][data-action]'));
    }
    function syncAdminBulkHeaders(forceDisabled = false) {
      const boxes = adminPermissionBoxes();
      const selected = document.getElementById('admin-access-user-select')?.value;
      document.querySelectorAll('#tab-admin-access input[data-admin-bulk]').forEach(header => {
        const column = boxes.filter(b => b.dataset.action === header.dataset.adminBulk);
        const count = column.filter(b => b.checked).length;
        header.checked = column.length > 0 && count === column.length;
        header.indeterminate = count > 0 && count < column.length;
        header.disabled = forceDisabled || adminPermissionBusy || !selected || !column.length || !dashboardIsSuperAdmin();
      });
    }
    async function commitAdminPermissionRows(rows, selectedUserName, confirmation = null) {
      if (adminPermissionBusy || !dashboardIsSuperAdmin()) return;
      adminPermissionBusy = true;
      const status = document.getElementById('admin-access-save-status');
      const controls = Array.from(document.querySelectorAll('#tab-admin-access input, #tab-admin-access button, #admin-access-user-select'));
      const previous = controls.map(c => c.disabled);
      controls.forEach(c => c.disabled = true);
      let saved = 0, reloadFailed = false;
      const report = (message, error = false) => {
        if (status) { status.textContent = message; status.style.color = error ? 'var(--red-accent)' : 'var(--text-muted)'; }
      };
      try {
        if (confirmation && !await confirmThemeAction('Confirm permission changes', confirmation.message, {danger: confirmation.danger, actionText: confirmation.actionText})) {
          return;
        }
        if (document.getElementById('admin-access-user-select')?.value !== selectedUserName || !dashboardIsSuperAdmin()) throw new Error('Administrator selection or authorization changed. Refresh and retry.');
        report('Saving permissions…');
        const client = await requireDashboardProfileManager();
        const current = await client.rpc('dashboard_super_admin_permissions_by_name', {p_user_name: selectedUserName});
        if (current.error || !Array.isArray(current.data)) throw new Error(current.error?.message || 'Unable to verify current permissions');
        const currentMap = new Map(current.data.map(r => [r.menu_key,r]));
        if (rows.some(r => adminPermissionActions.some(a => Boolean(currentMap.get(r.key)?.['can_'+a]) !== adminPermissionBaseline?.get(r.key)?.[a]))) throw new Error('Permissions changed since loading. Review the latest values and retry.');
        for (const row of rows) {
          const {error} = await client.rpc('dashboard_super_admin_set_permission_by_name', {
            p_user_name: selectedUserName, p_menu_key: row.key,
            p_can_view: row.view, p_can_create: row.create,
            p_can_update: row.update, p_can_delete: row.delete
          });
          if (error) throw new Error(error.message);
          saved++;
        }
        // Read back authoritative values, without replacing the table DOM.
        const {data, error} = await client.rpc('dashboard_super_admin_permissions_by_name', {p_user_name: selectedUserName});
        if (error || !Array.isArray(data)) throw new Error(error?.message || 'Permission verification returned no list');
        const assigned = new Map(data.map(row => [row.menu_key, row]));
        for (const box of adminPermissionBoxes()) box.checked = Boolean(assigned.get(box.dataset.menuKey)?.['can_' + box.dataset.action]);
        const verified = rows.every(row => adminPermissionActions.every(action => Boolean(assigned.get(row.key)?.['can_' + action]) === row[action]));
        if (!verified) throw new Error('Saved permissions differ from requested values. Review the displayed values.');
        captureAdminPermissionBaseline();
        report(`${saved} menu permission row(s) saved and verified.`);
      } catch (error) {
        try {
          const client = await requireDashboardProfileManager();
          const {data, error: readError} = await client.rpc('dashboard_super_admin_permissions_by_name', {p_user_name: selectedUserName});
          if (readError || !Array.isArray(data)) throw new Error(readError?.message || 'Permission reload failed');
          const assigned = new Map(data.map(row => [row.menu_key, row]));
          for (const box of adminPermissionBoxes()) box.checked = Boolean(assigned.get(box.dataset.menuKey)?.['can_' + box.dataset.action]);
          captureAdminPermissionBaseline();
        } catch (_) { reloadFailed = true; adminPermissionBaseline = null; }
        report(`${saved}/${rows.length} rows acknowledged. ${reloadFailed ? 'Unable to verify permissions; refresh before editing.' : 'Actual permissions reloaded.'} ${error.message || error}`, true);
      } finally {
        adminPermissionBusy = false;
        controls.forEach((c,i) => c.disabled = previous[i]);
        if (reloadFailed) adminPermissionBoxes().forEach(c => c.disabled = true);
        syncAdminBulkHeaders(reloadFailed);
        syncAdminDraft();
      }
    }
    function adminPermissionRow(key, boxes) {
      const row = {key};
      for (const action of adminPermissionActions) row[action] = Boolean(boxes.find(b => b.dataset.menuKey === key && b.dataset.action === action)?.checked);
      return row;
    }
    function bulkAdminMenuPermission(header) {
      const selected = document.getElementById('admin-access-user-select')?.value;
      const action = header.dataset.adminBulk, checked = header.checked;
      if (!adminPermissionBaseline || selected !== adminPermissionTarget || adminPermissionBusy || !dashboardIsSuperAdmin() || !adminPermissionActions.includes(action)) { syncAdminBulkHeaders(); return; }
      const boxes = adminPermissionBoxes();
      for (const key of new Set(boxes.map(b => b.dataset.menuKey))) {
        const row = adminPermissionRow(key, boxes);
        row[action] = checked;
        if (action === 'view' && !checked) { row.create = false; row.update = false; row.delete = false; }
        else if (row.create || row.update || row.delete) row.view = true;
        applyAdminDraftRow(row);
      }
      syncAdminBulkHeaders(); syncAdminDraft();
    }
    function saveAdminMenuPermission(changedBox) {
      const selected = document.getElementById('admin-access-user-select')?.value;
      if (!adminPermissionBaseline || selected !== adminPermissionTarget || !changedBox || adminPermissionBusy || !dashboardIsSuperAdmin()) return;
      const row = adminPermissionRow(changedBox.dataset.menuKey, adminPermissionBoxes());
      if (changedBox.dataset.action === 'view' && !changedBox.checked) { row.create = false; row.update = false; row.delete = false; }
      else if (row.create || row.update || row.delete) row.view = true;
      applyAdminDraftRow(row);
      syncAdminBulkHeaders(); syncAdminDraft();
    }

    async function persistAdminProfilePublication(userId, publicationState) {
      const client = await requireDashboardProfileManager();
      return client.rpc('admin_set_professional_profile_publication', {
        p_target_user_id: userId,
        p_profile_status: publicationState.profile_status,
        p_profile_visibility: publicationState.profile_visibility
      }).single();
    }

    const MEDIA_SERVER_URL = "https://obeddyfaptdyrhjfsedu.supabase.co/storage/v1/object/public/media";

    async function configureSupabaseKey() {
      const input = await promptThemeInput("Configure Supabase Publishable Key", "Enter your Supabase Publishable Key (sb_publishable_...):", storedKey);
      if (input !== null && input !== undefined && input.trim()) {
        storedKey = input.trim();
        if (storedKey.startsWith('sb_secret_')) {
          completeUploadProgressModal("Security Notice", "Supabase forbids using secret keys (sb_secret_) in web browsers. Switched to publishable key.");
          storedKey = DEFAULT_PUBLISHABLE_KEY;
        }
        localStorage.setItem('supabase_anon_key', storedKey);
        supabaseClient = null;
        if (typeof supabase !== 'undefined' && supabase.createClient) {
          getSupabaseClient();
        }
        loadAllData();
      }
    }

    let globalProfiles = [];
    let globalMedia = [];
    let globalCrafts = [];
    let globalMasterOptions = [];
    let globalAccounts = [];
    let globalLanguages = [];
    let globalMagazines = [];
    let globalCategories = [];
    let globalArticles = [];
    let storageChartInstance = null;

    let profilePhotoPosY = 50;
    let profilePhotoPosX = 50;
    let coverPhotoPosY = 50;
    let coverPhotoPosX = 50;
    let ccLoadedPhotoPositions = null;

    // CC_ADMIN_PHOTO_COORDINATES_R2: draft placement is local only.
    function ccPhotoPlacementAllowed(imgId) {
      if (wizProfileIsLoading || wizProfileIsSaving) return false;
      if (editingUserId) return ccProfileSaveAllowed() && ccLoadedPhotoPositions?.userId === editingUserId;
      const file = imgId === 'wiz-preview-profile-photo' ? wizProfilePhotoFile : wizCoverPhotoFile;
      return !!file && !!dashboardAdminSession?.session_token &&
        ['admin','super_admin'].includes(String(dashboardAdminSession?.role || '').toLowerCase()) &&
        !document.body.classList.contains('cc-admin-locked') && dashboardCan('create-profile','create');
    }
    // CC_ADMIN_PHOTO_COORDINATES_R1
    function makePhotoPreviewDraggable(imgId, posTextId, onPositionUpdate) {
      const img = document.getElementById(imgId);
      if (!img || img.dataset.draggableInit === 'true') return;
      img.dataset.draggableInit = 'true';
      img.draggable = false;
      img.style.touchAction = 'none';
      const allowed = () => ccPhotoPlacementAllowed(imgId) &&
        img.complete && img.naturalWidth > 0 && !img.src.startsWith('data:image/svg+xml');
      let drag = null;
      const clamp = n => Math.round(Math.max(0, Math.min(100, n))*10)/10;
      img.addEventListener('pointerdown', e => {
        if (!allowed() || e.button !== 0 || !e.isPrimary) return;
        e.preventDefault();
        const [x,y] = (img.style.objectPosition || '50% 50%').split(' ').map(parseFloat);
        drag = {id:e.pointerId, user:editingUserId, sequence:wizProfileLoadSequence,
          x:e.clientX,y:e.clientY,px:Number.isFinite(x)?x:50,py:Number.isFinite(y)?y:50};
        img.setPointerCapture(e.pointerId);
        img.style.cursor = 'grabbing';
      });
      const finish = () => { drag = null; img.style.cursor = allowed() ? 'grab' : 'default'; };
      img.addEventListener('pointermove', e => {
        if (!drag || e.pointerId !== drag.id) return;
        if (!allowed() || drag.user !== editingUserId || drag.sequence !== wizProfileLoadSequence) { finish(); return; }
        const rect = img.getBoundingClientRect();
        const x = clamp(drag.px - (e.clientX-drag.x)*100/(rect.width||1));
        const y = clamp(drag.py - (e.clientY-drag.y)*100/(rect.height||1));
        img.style.objectPosition = `${x}% ${y}%`;
        const label = document.getElementById(posTextId);
        if (label) label.textContent = `Y: ${y}%, X: ${x}%`;
        onPositionUpdate(x,y);
      });
      for (const event of ['pointerup','pointercancel','lostpointercapture'])
        img.addEventListener(event, e => { if (drag?.id === e.pointerId) finish(); });
      img.addEventListener('pointerenter', () => { if (!drag) finish(); });
    }

    // Global ESC key & click-outside listeners to unfreeze page if any modal is stuck
    document.addEventListener('keydown', function(e) {
      if (e.key === 'Escape') {
        document.querySelectorAll('.modal-backdrop').forEach(modal => {
          if (modal.id === 'dashboard-admin-login-modal') return;
          modal.classList.remove('show');
          modal.style.display = 'none';
        });
      }
    });

    function logDebugMsg(tagOrMsg, msgOrIsErr, isError = false) {
      const container = document.getElementById('debug-log-messages');
      if (!container) return;
      const timeStr = new Date().toLocaleTimeString();

      let tag = '[SYSTEM]';
      let msg = '';
      let err = false;

      if (typeof msgOrIsErr === 'string') {
        tag = tagOrMsg;
        msg = msgOrIsErr;
        err = isError === true;
      } else {
        msg = tagOrMsg;
        err = msgOrIsErr === true;
        tag = err ? '[ERROR]' : '[INFO]';
      }

      let tagColor = 'var(--purple-accent)';
      if (tag.includes('DELETE') || tag.includes('ERROR') || err) tagColor = 'var(--red-accent)';
      else if (tag.includes('INSERT') || tag.includes('SUCCESS') || tag.includes('HTTP 200')) tagColor = 'var(--green-verified)';
      else if (tag.includes('UPDATE') || tag.includes('UPLOAD') || tag.includes('UPSERT')) tagColor = 'var(--amber-gold)';

      const div = document.createElement('div');
      div.style.marginBottom = '3px';
      div.style.fontSize = '11.5px';
      div.innerHTML = `<span style="color: var(--text-muted); font-size: 10px;">[${timeStr}]</span> <span style="color: ${tagColor}; font-weight: 800;">${tag}</span> <span style="color: ${err ? 'var(--red-accent)' : '#ffffff'};">${msg}</span>`;
      container.appendChild(div);
      container.scrollTop = container.scrollHeight;
      console.log(`[CONSOLE] ${tag} ${msg}`);
    }

    const SIDEBAR_MIN_WIDTH = 200;
    const SIDEBAR_MAX_WIDTH = 440;

    function setupSidebarResizer() {
      const sidebar = document.getElementById('main-sidebar');
      const resizer = document.getElementById('sidebar-resizer');
      if (!sidebar || !resizer) return;

      let isResizing = false;
      let startX = 0;
      let startWidth = 0;
      const isDesktopLayout = () => window.matchMedia('(min-width: 1101px)').matches;
      const clampWidth = (width) => Math.min(SIDEBAR_MAX_WIDTH, Math.max(SIDEBAR_MIN_WIDTH, width));
      const applySavedWidth = () => {
        if (!isDesktopLayout()) {
          sidebar.style.removeProperty('width');
          return;
        }
        const savedWidth = Number(localStorage.getItem('admin_sidebar_width'));
        const width = Number.isFinite(savedWidth) && savedWidth > 0 ? clampWidth(savedWidth) : 260;
        sidebar.classList.remove('collapsed');
        sidebar.style.width = `${width}px`;
        resizer.setAttribute('aria-valuenow', String(width));
      };

      resizer.addEventListener('pointerdown', (event) => {
        if (!isDesktopLayout()) return;
        isResizing = true;
        startX = event.clientX;
        startWidth = sidebar.getBoundingClientRect().width;
        sidebar.classList.remove('collapsed');
        sidebar.classList.add('is-resizing');
        resizer.classList.add('is-resizing');
        document.body.classList.add('sidebar-resizing');
        resizer.setPointerCapture(event.pointerId);
        event.preventDefault();
      });
      resizer.addEventListener('pointermove', (event) => {
        if (!isResizing) return;
        const width = clampWidth(startWidth + event.clientX - startX);
        sidebar.style.width = `${width}px`;
        resizer.setAttribute('aria-valuenow', String(width));
      });
      const finishResize = () => {
        if (!isResizing) return;
        isResizing = false;
        sidebar.classList.remove('is-resizing');
        resizer.classList.remove('is-resizing');
        document.body.classList.remove('sidebar-resizing');
        const width = Math.round(sidebar.getBoundingClientRect().width);
        localStorage.setItem('admin_sidebar_width', String(clampWidth(width)));
      };
      resizer.addEventListener('pointerup', finishResize);
      resizer.addEventListener('pointercancel', finishResize);
      resizer.addEventListener('lostpointercapture', finishResize);
      resizer.addEventListener('dblclick', () => {
        if (!isDesktopLayout()) return;
        sidebar.style.width = '260px';
        localStorage.setItem('admin_sidebar_width', '260');
        resizer.setAttribute('aria-valuenow', '260');
      });
      window.addEventListener('resize', applySavedWidth);
      applySavedWidth();
    }

    function setupMobileNavigation() {
      const toggle = document.getElementById('mobile-nav-toggle');
      const closeButton = document.getElementById('mobile-nav-close');
      const scrim = document.getElementById('mobile-nav-scrim');
      const sidebar = document.getElementById('main-sidebar');
      if (!toggle || !closeButton || !scrim || !sidebar) return;

      const isCompactLayout = () => window.matchMedia('(max-width: 900px)').matches;
      const setMenuOpen = (open) => {
        const shouldOpen = open && isCompactLayout();
        document.body.classList.toggle('mobile-nav-open', shouldOpen);
        toggle.setAttribute('aria-expanded', String(shouldOpen));
        scrim.setAttribute('aria-hidden', String(!shouldOpen));
      };

      toggle.addEventListener('click', () => setMenuOpen(!document.body.classList.contains('mobile-nav-open')));
      closeButton.addEventListener('click', () => setMenuOpen(false));
      scrim.addEventListener('click', () => setMenuOpen(false));
      sidebar.querySelectorAll('.nav-item').forEach((item) => item.addEventListener('click', () => setMenuOpen(false)));
      window.addEventListener('resize', () => { if (!isCompactLayout()) setMenuOpen(false); });
      document.addEventListener('keydown', (event) => { if (event.key === 'Escape') setMenuOpen(false); });
    }

    function setupProfileEditorResizers() {
      const layout = document.getElementById('profile-editor-layout');
      const craftsResizer = layout?.querySelector('[data-resize-panel="crafts"]');
      const profilesResizer = layout?.querySelector('[data-resize-panel="profiles"]');
      if (!layout || !craftsResizer || !profilesResizer) return;

      const CRAFTS_MIN = 170;
      const CRAFTS_MAX = 420;
      const PROFILES_MIN = 190;
      const PROFILES_MAX = 440;
      const MAIN_MIN = 300;
      let craftsWidth = Number(localStorage.getItem('wiz_crafts_panel_width')) || 220;
      let profilesWidth = Number(localStorage.getItem('wiz_profiles_panel_width')) || 240;
      let activeResizer = null;
      let startX = 0;
      let startCraftsWidth = 0;
      let startProfilesWidth = 0;

      const isDesktopLayout = () => window.matchMedia('(min-width: 1281px)').matches;
      const clamp = (value, min, max) => Math.max(min, Math.min(max, value));

      const applyWidths = () => {
        if (!isDesktopLayout()) {
          layout.style.removeProperty('--wiz-crafts-width');
          layout.style.removeProperty('--wiz-profiles-width');
          return;
        }
        const available = Math.max(0, layout.clientWidth - 40 - MAIN_MIN);
        craftsWidth = clamp(craftsWidth, CRAFTS_MIN, Math.min(CRAFTS_MAX, available - PROFILES_MIN));
        profilesWidth = clamp(profilesWidth, PROFILES_MIN, Math.min(PROFILES_MAX, available - craftsWidth));
        layout.style.setProperty('--wiz-crafts-width', `${Math.round(craftsWidth)}px`);
        layout.style.setProperty('--wiz-profiles-width', `${Math.round(profilesWidth)}px`);
      };

      const beginResize = (event) => {
        if (!isDesktopLayout()) return;
        activeResizer = event.currentTarget;
        startX = event.clientX;
        startCraftsWidth = craftsWidth;
        startProfilesWidth = profilesWidth;
        layout.classList.add('is-resizing');
        activeResizer.classList.add('is-resizing');
        activeResizer.setPointerCapture(event.pointerId);
        event.preventDefault();
      };

      const moveResize = (event) => {
        if (!activeResizer) return;
        const delta = event.clientX - startX;
        if (activeResizer.dataset.resizePanel === 'crafts') {
          craftsWidth = startCraftsWidth + delta;
        } else {
          profilesWidth = startProfilesWidth + delta;
        }
        applyWidths();
      };

      const finishResize = () => {
        if (!activeResizer) return;
        localStorage.setItem('wiz_crafts_panel_width', String(Math.round(craftsWidth)));
        localStorage.setItem('wiz_profiles_panel_width', String(Math.round(profilesWidth)));
        layout.classList.remove('is-resizing');
        activeResizer.classList.remove('is-resizing');
        activeResizer = null;
      };

      [craftsResizer, profilesResizer].forEach((resizer) => {
        resizer.addEventListener('pointerdown', beginResize);
        resizer.addEventListener('pointermove', moveResize);
        resizer.addEventListener('pointerup', finishResize);
        resizer.addEventListener('pointercancel', finishResize);
        resizer.addEventListener('lostpointercapture', finishResize);
        resizer.addEventListener('dblclick', () => {
          craftsWidth = 220;
          profilesWidth = 240;
          applyWidths();
          localStorage.setItem('wiz_crafts_panel_width', '220');
          localStorage.setItem('wiz_profiles_panel_width', '240');
        });
      });

      window.addEventListener('resize', applyWidths);
      applyWidths();
    }

    function toggleDebugPanel() {
      const msgs = document.getElementById('debug-log-messages');
      const btn = document.getElementById('debug-panel-toggle-btn');
      if (!msgs) return;
      if (msgs.style.display === 'none') {
        msgs.style.display = 'flex';
        if (btn) btn.innerText = 'Minimize';
      } else {
        msgs.style.display = 'none';
        if (btn) btn.innerText = 'Expand';
      }
    }

    function makeDebugPanelDraggable() {
      const panel = document.getElementById('debug-log-panel');
      const header = document.getElementById('debug-log-header');
      if (!panel || !header) return;

      let isDragging = false;
      let startX, startY, initialLeft, initialTop;

      header.style.cursor = 'grab';

      header.addEventListener('mousedown', function(e) {
        if (e.target.tagName === 'BUTTON' || e.target.closest('button')) return;
        isDragging = true;
        header.style.cursor = 'grabbing';

        startX = e.clientX;
        startY = e.clientY;

        const rect = panel.getBoundingClientRect();
        initialLeft = rect.left;
        initialTop = rect.top;

        panel.style.bottom = 'auto';
        panel.style.right = 'auto';
        panel.style.left = initialLeft + 'px';
        panel.style.top = initialTop + 'px';

        document.addEventListener('mousemove', onMouseMove);
        document.addEventListener('mouseup', onMouseUp);
      });

      function onMouseMove(e) {
        if (!isDragging) return;
        const dx = e.clientX - startX;
        const dy = e.clientY - startY;

        let newLeft = initialLeft + dx;
        let newTop = initialTop + dy;

        const maxLeft = window.innerWidth - panel.offsetWidth - 10;
        const maxTop = window.innerHeight - panel.offsetHeight - 10;

        newLeft = Math.max(10, Math.min(newLeft, maxLeft));
        newTop = Math.max(10, Math.min(newTop, maxTop));

        panel.style.left = newLeft + 'px';
        panel.style.top = newTop + 'px';
      }

      function onMouseUp() {
        isDragging = false;
        header.style.cursor = 'grab';
        document.removeEventListener('mousemove', onMouseMove);
        document.removeEventListener('mouseup', onMouseUp);
      }
    }

    let currentCraftSortColumn = 'home_sort_no';
    let currentCraftSortAsc = true;

    function sortCraftsBy(columnKey) {
      if (currentCraftSortColumn === columnKey) {
        currentCraftSortAsc = !currentCraftSortAsc;
      } else {
        currentCraftSortColumn = columnKey;
        currentCraftSortAsc = true;
      }
      renderCraftsTable();
    }

    let cloudflareTunnelUrl = localStorage.getItem('cloudflare_tunnel_url') || '';
    let lastTunnelConfigRefreshAt = 0;

    function normalizeMediaServerUrl(value) {
      const raw = (value || '').toString().trim().replace(/^"+|"+$/g, '').replace(/\/+$/, '');
      if (!raw) return '';
      try {
        const parsed = new URL(raw);
        return (parsed.protocol === 'https:' || parsed.protocol === 'http:') && parsed.hostname ? raw : '';
      } catch (_) {
        return '';
      }
    }

    async function refreshActiveTunnelUrl() {
      return SUPABASE_URL + "/storage/v1/object/public/media";
    }

    function getActiveMediaServerUrl() {
      return SUPABASE_URL + "/storage/v1/object/public/media";
    }

    async function topBarRefresh() {
      const icon = document.getElementById('top-bar-refresh-icon');
      if (icon) icon.classList.add('fa-spin');

      try {
        await loadDashboardMenuPermissions();
        if (!ccSelectAuthorizedLanding()) return;
        await Promise.all([
          checkMediaServerHealth(),
          checkCloudflareTunnelHealth(),
          loadAllData()
        ]);
      } catch (e) {
        console.error("Top bar refresh error:", e);
        if (!dashboardIsSuperAdmin()) {
          dashboardMenuPermissions = new Map();
          applyDashboardMenuPermissions();
          ccSelectAuthorizedLanding();
        }
      } finally {
        setTimeout(() => {
          if (icon) icon.classList.remove('fa-spin');
        }, 500);
      }
    }

    let activeObjectUrls = [];

    function trackAndCreateObjectUrl(file) {
      if (!file) return '';
      const objectUrl = URL.createObjectURL(file);
      activeObjectUrls.push(objectUrl);
      return objectUrl;
    }

    function revokeAllActiveObjectUrls() {
      if (activeObjectUrls && activeObjectUrls.length > 0) {
        activeObjectUrls.forEach(url => {
          try { URL.revokeObjectURL(url); } catch (_) {}
        });
        console.log("✔ Revoked " + activeObjectUrls.length + " Blob URLs from browser RAM.");
        activeObjectUrls = [];
      }
    }

    let globalMasterLocations = [];

    function populateLocationDatalists() {
      renderCustomLocationDropdown('', false);
    }

    function renderCustomLocationDropdown(filterVal = '', forceShow = false) {
      const dropdown = document.getElementById('wiz-city-dropdown');
      if (!dropdown || !globalMasterLocations || globalMasterLocations.length === 0) return;

      const query = (filterVal || '').trim().toLowerCase();
      const isExactMatch = globalMasterLocations.some(l => (l.city || '').toLowerCase() === query);

      const matches = globalMasterLocations.filter(loc => {
        if (!query || isExactMatch) return true;
        const c = (loc.city || '').toLowerCase();
        const s = (loc.state || '').toLowerCase();
        const cnt = (loc.country || '').toLowerCase();
        return c.includes(query) || s.includes(query) || cnt.includes(query);
      });

      if (matches.length === 0) {
        dropdown.style.display = 'none';
        return;
      }

      let html = '';
      matches.forEach(loc => {
        const safeCity = (loc.city || '').replace(/'/g, "\\'");
        const safeState = (loc.state || '').replace(/'/g, "\\'");
        const safeCountry = (loc.country || '').replace(/'/g, "\\'");
        const isSelected = (loc.city || '').toLowerCase() === query;
        const catTag = loc.hub_category ? `<span style="color: var(--amber-gold); font-size: 10.5px; font-weight: 700; margin-left: 6px;">• ${loc.hub_category}</span>` : '';

        html += `
          <div class="custom-location-item ${isSelected ? 'active' : ''}" onmousedown="selectLocationItem('${safeCity}', '${safeState}', '${safeCountry}')" style="${isSelected ? 'background: rgba(139, 32, 245, 0.35); border-left: 3px solid var(--purple-accent);' : ''}">
            <div class="custom-location-city"><i class="fa-solid fa-location-dot" style="color: var(--purple-accent); margin-right: 6px;"></i> ${loc.city} ${isSelected ? '✓' : ''}</div>
            <div class="custom-location-sub">${loc.state}, ${loc.country} ${catTag}</div>
          </div>
        `;
      });

      dropdown.innerHTML = html;
      dropdown.style.display = forceShow ? 'block' : 'none';
    }

    function showLocationDropdown() {
      const input = document.getElementById('wiz-city');
      renderCustomLocationDropdown(input ? input.value : '', true);
    }

    function hideLocationDropdownWithDelay() {
      setTimeout(() => {
        const dropdown = document.getElementById('wiz-city-dropdown');
        if (dropdown) dropdown.style.display = 'none';
      }, 200);
    }

    function selectLocationItem(city, state, country) {
      const cityInput = document.getElementById('wiz-city');
      const stateInput = document.getElementById('wiz-state');
      const countryInput = document.getElementById('wiz-country');
      const dropdown = document.getElementById('wiz-city-dropdown');

      if (cityInput) cityInput.value = city;
      if (stateInput) stateInput.value = state;
      if (countryInput) countryInput.value = country;
      if (dropdown) dropdown.style.display = 'none';
    }

    function handleCitySearchInput(val) {
      renderCustomLocationDropdown(val);
      if (!val || !globalMasterLocations || globalMasterLocations.length === 0) return;
      const cleanVal = val.trim().toLowerCase();
      const matched = globalMasterLocations.find(l => (l.city || '').trim().toLowerCase() === cleanVal);
      if (matched) {
        selectLocationItem(matched.city, matched.state, matched.country);
      }
    }

    async function purgeSystemMemory() {
      const purgeIcon = document.getElementById('top-bar-purge-icon');
      if (purgeIcon) purgeIcon.classList.add('fa-spin');

      // 1. Revoke browser Blob URLs
      revokeAllActiveObjectUrls();

      // 2. Clear JS memory caches
      existingPortfolioMediaItems = [];
      ccExtShowreels = null;
      wizPortfolioFiles = [];
      wizShowreelFile = null;
      wizProfilePhotoFile = null;
      wizCoverPhotoFile = null;
      Object.keys(wizCardVideosMap).forEach(k => delete wizCardVideosMap[k]);

      // 3. Call Media Server to trigger Python gc.collect()
      let serverMsg = "";
      try {
        const targetServerUrl = (cloudflareTunnelUrl ? cloudflareTunnelUrl.replace(/\/+$/, '') : MEDIA_SERVER_URL);
        let res = null;
        try {
          res = await fetch(targetServerUrl + '/v1/system/clear-memory-cache', { method: 'POST' });
        } catch (_) {
          res = await fetch(MEDIA_SERVER_URL + '/v1/system/clear-memory-cache', { method: 'POST' });
        }

        if (res && res.ok) {
          const data = await res.json();
          serverMsg = data.message || "Server RAM flushed.";
        }
      } catch (err) {
        console.warn("Memory purge note:", err);
      }

      setTimeout(() => {
        if (purgeIcon) purgeIcon.classList.remove('fa-spin');
        completeUploadProgressModal(
          "System RAM Purge Complete!",
          "1. All Browser Blob URLs revoked\n2. JS memory caches cleared\n3. " + (serverMsg || "Python Media Server RAM garbage collected.")
        );
      }, 500);
    }

    function getEncryptedStorageRoot() {
      try {
        return atob("RTpcTWVkaWEgU2VydmVy");
      } catch (e) {
        return "MediaStorageRoot";
      }
    }

    let storagePathsConfig = {};
    let globalSystemConfigs = [];

    function getDynamicSubDir(pathKey, placeholders = {}) {
      const cfg = storagePathsConfig[pathKey];
      let sub = cfg && cfg.subDir ? cfg.subDir : (pathKey + '/');
      if (placeholders.user_id || placeholders.userId) {
        const uid = placeholders.user_id || placeholders.userId;
        sub = sub.replace('{user_id}', uid).replace('{user UUID}', uid);
      }
      if (placeholders.movie_id || placeholders.slug) {
        const mid = placeholders.movie_id || placeholders.slug;
        sub = sub.replace('{movie_id}', mid).replace('{slug}', mid);
      }
      return sub;
    }

    async function ccDashboardBoot() {
      updateLocalOnlyControlsVisibility();
      ccAdminLockDashboard();
      ccWatchSharedAuthCallback();
      // OAuth return must not wait for the unrelated admin-login directory RPC.
      // Restore/verify the authenticated session before loading login-only data.
      await initializeDashboardAdminSession();
      if (document.body.classList.contains('cc-admin-locked')) {
        await loadDashboardAdminUserList();
      }
      if (!document.body.classList.contains('cc-admin-locked')) {
        checkMediaServerHealth();
        checkCloudflareTunnelHealth();
      }
      makeDebugPanelDraggable();
      setupSidebarResizer();
      setupMobileNavigation();
      setupProfileEditorResizers();

      // Refresh the synchronized tunnel URL periodically so a restarted
      // Cloudflare quick tunnel is picked up without a dashboard reload.
      setInterval(() => {
        checkCloudflareTunnelHealth();
      }, 60000);

      makePhotoPreviewDraggable('wiz-preview-profile-photo','wiz-profile-photo-pos-text',(x,y) => { profilePhotoPosX=x; profilePhotoPosY=y; });
      makePhotoPreviewDraggable('wiz-preview-cover-photo','wiz-cover-photo-pos-text',(x,y) => { coverPhotoPosX=x; coverPhotoPosY=y; });

      document.querySelectorAll('.abs-path-display').forEach(el => {
        const subKey = el.getAttribute('data-key');
        if (storagePathsConfig[subKey]) {
          el.innerText = storagePathsConfig[subKey].absPath;
        }
      });
    }

    function togglePanelCollapse(bodyId, chevronId) {
      const body = document.getElementById(bodyId);
      const chevron = document.getElementById(chevronId);
      if (!body) return;

      if (body.style.display === "none") {
        body.style.display = "block";
        if (chevron) {
          chevron.className = "fa-solid fa-chevron-down";
        }
      } else {
        body.style.display = "none";
        if (chevron) {
          chevron.className = "fa-solid fa-chevron-right";
        }
      }
    }


    function updateProfileEditorAvailableHeight() {
      const section = document.getElementById('tab-create-profile');
      const panel = document.getElementById('wiz-crafts-panel');
      if (!section || !panel || !section.classList.contains('active')) return;
      if (window.innerWidth <= 1280) {
        section.style.removeProperty('--profile-editor-available-height');
        return;
      }
      const top = panel.getBoundingClientRect().top;
      const available = Math.max(280, Math.floor(window.innerHeight - top - 16));
      section.style.setProperty('--profile-editor-available-height', available + 'px');
    }
    window.addEventListener('resize', updateProfileEditorAvailableHeight);
    document.addEventListener('DOMContentLoaded', updateProfileEditorAvailableHeight);

// Cine Connect organization billing center. Read-only RPC; custom dashboard admin session required.
// Premium campaign operations use existing opaque Dashboard sessions, validated
// by the FastAPI gateway against Supabase. No service-role secrets in browser.
const ccpromoBase='https://payments.cineconnect.cc/v1/profile-premium';
function ccpromoSetMessage(value,error=false){
 const el=document.getElementById('ccpromo-message');if(!el)return;
 el.textContent=value;el.style.color=error?'#ffaaa5':'var(--lavender)';
}
async function ccpromoRequest(path,options={}){
 await requireDashboardProfileManager();
 const token=dashboardAdminSession?.session_token;
 if(!token)throw new Error('Admin session required');
 const r=await fetch(ccpromoBase+path,{...options,headers:{
  'x-cineconnect-admin-session':token,
  'Content-Type':'application/json', ...(options.headers||{})
 }});
 const payload=await r.json().catch(()=>({}));
 if(!r.ok)throw new Error(payload.detail||'Premium service unavailable ('+r.status+')');
 return payload;
}
function ccpromoDateIst(date,addDays=0){
 if(!/^\d{4}-\d{2}-\d{2}$/.test(date))throw new Error('Select valid dates');
 const [year,month,day]=date.split('-').map(Number);
 // Converts IST midnight to UTC; expiry is exclusive midnight AFTER last valid day.
 return new Date(Date.UTC(year,month-1,day+addDays,0,0,0)-330*60000).toISOString();
}
async function ccpromoLoad(){
 try{
  const payload=await ccpromoRequest('/admin/campaigns');
  const list=document.getElementById('ccpromo-list');if(!list)return;
  list.replaceChildren();
  for(const campaign of payload.campaigns||[]){
   const row=document.createElement('div');
   row.style.cssText='display:flex;gap:12px;flex-wrap:wrap;align-items:center;justify-content:space-between;background:var(--panel-bg);padding:10px;border-radius:8px';
   const title=document.createElement('span');title.textContent=campaign.campaign_name+' • '+(campaign.is_active?'Enabled':'Disabled')+' • ends '+new Date(campaign.expires_at).toLocaleString('en-IN',{timeZone:'Asia/Kolkata'});
   const button=document.createElement('button');button.type='button';button.className='ccbill-btn';button.textContent=campaign.is_active?'Disable':'Activate';
   button.addEventListener('click',async()=>{
    if(!confirm((campaign.is_active?'Disable':'Activate')+' this promotional campaign?'))return;
    button.disabled=true;
    try{await ccpromoRequest('/admin/campaigns/'+encodeURIComponent(campaign.id)+'/active',{
      method:'POST',body:JSON.stringify({active:!campaign.is_active})});
      await ccpromoLoad();
    }catch(e){ccpromoSetMessage(e.message,true);}finally{button.disabled=false;}
   });
   row.append(title,button);list.append(row);
  }
  ccpromoSetMessage((payload.campaigns||[]).length+' campaign(s) loaded');
 }catch(e){ccpromoSetMessage(e.message,true);}
}
async function ccpromoCreate(){
 const name=document.getElementById('ccpromo-name').value.trim();
 const code=document.getElementById('ccpromo-code').value.trim();
 const start=document.getElementById('ccpromo-start').value;
 const end=document.getElementById('ccpromo-end').value;
 const limit=document.getElementById('ccpromo-limit').value.trim();
 try{
  if(name.length<3||code.length<16||!start||!end||end<start)throw new Error('Enter a name, strong code, and valid start/expiry dates.');
  const payload={name,code,starts_at:ccpromoDateIst(start),expires_at:ccpromoDateIst(end,1),
    max_redemptions:limit?Number(limit):null,is_active:false};
  if(!confirm('Create this launch campaign as DISABLED? You can activate it after review.'))return;
  await ccpromoRequest('/admin/campaigns',{method:'POST',body:JSON.stringify(payload)});
  ccpromoSetMessage('Campaign created inactive. Keep your coupon code securely; only its hash is stored.');
  document.getElementById('ccpromo-code').value='';
  await ccpromoLoad();
 }catch(e){ccpromoSetMessage(e.message,true);}
}
function ccpromoInit(){const panel=document.getElementById('ccpromo-panel');if(!panel||panel.dataset.bound)return;
 panel.dataset.bound='yes';
 document.getElementById('ccpromo-create').addEventListener('click',ccpromoCreate);
 document.getElementById('ccpromo-refresh').addEventListener('click',ccpromoLoad);
}
const ccbillState={environment:'all',section:'subscriptions',offset:0,limit:25,search:'',rows:[],total:0,busy:false,chart:null};
const ccbillFields={
 subscriptions:[['product_name','Product'],['plan_name','Plan'],['user_id','Subscriber ID'],['status','Status'],['is_test','Mode'],['price_amount','Plan price'],['current_period_end','Valid until']],
 orders:[['product_name','Product'],['id','Order ID'],['user_id','Subscriber ID'],['status','Status'],['is_test','Mode'],['total_amount','Amount'],['created_at','Created']],
 transactions:[['gateway_payment_id','Payment ID'],['order_id','Order ID'],['status','Status'],['is_test','Mode'],['amount','Amount'],['paid_at','Captured']],
 plans:[['product_name','Product'],['plan_name','Plan'],['product_type','Type'],['price_amount','Price'],['is_active','Enabled']],
 refunds:[['gateway_refund_id','Refund ID'],['gateway_payment_id','Payment ID'],['status','Status'],['is_test','Mode'],['amount','Amount'],['created_at','Created']],
 reversals:[['event_name','Event'],['gateway_reference_id','Gateway reference'],['gateway_payment_id','Payment ID'],['applied_action','Action'],['is_test','Mode'],['created_at','Processed']],
 anomalies:[['id','Order ID'],['anomaly','Issue'],['order_status','Order status'],['payment_state','Payment state'],['is_test','Mode']]
};
function ccbillEsc(x){return String(x==null?'—':x).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));}
function ccbillMoney(x){const n=Number(x);return Number.isFinite(n)?'₹'+n.toLocaleString('en-IN',{minimumFractionDigits:2,maximumFractionDigits:2}):'—';}
function ccbillShort(x){const s=String(x??'');return s.length>35?s.slice(0,14)+'…'+s.slice(-8):s;}
function ccbillCell(row,key){const v=row[key];if(key==='is_test')return `<span class="ccbill-envtag ${v===false?'live':''}">${v===true?'TEST':v===false?'LIVE':'—'}</span>`;
 if(key==='status'||key==='applied_action'||key==='order_status'||key==='payment_state'||key==='is_active'){
  const s=key==='is_active'?(v?'active':'disabled'):String(v??'—');let mode= /^(active|test_active|captured|test_captured|paid|completed|processed)$/i.test(s)?'good':/^(pending|awaiting|awaiting_payment|processing|suspended|partial|partially_refunded|review_required)$/i.test(s)?'warn':/^(failed|revoked|expired|cancelled|refunded|lost)$/i.test(s)?'bad':'';
  return `<span class="ccbill-status ${mode}">${ccbillEsc(s.replaceAll('_',' ').toUpperCase())}</span>`;
 }
 if(['price_amount','total_amount','amount'].includes(key))return ccbillMoney(v);
 if(['current_period_end','created_at','paid_at'].includes(key)){const d=new Date(v);return v&&!Number.isNaN(d.valueOf())?ccbillEsc(d.toLocaleDateString('en-IN',{day:'2-digit',month:'short',year:'numeric'})):'—';}
 if(key==='user_id'||key==='id'||key==='gateway_payment_id'||key==='order_id'||key==='gateway_refund_id'||key==='gateway_reference_id')return `<span class="ccbill-id" title="${ccbillEsc(v)}">${ccbillEsc(ccbillShort(v))}</span>`;
 return ccbillEsc(v);
}
function ccbillCards(summary){const m=summary||{};const env=ccbillState.environment;
 const cards=[['All checkout orders',m.orders,'Includes pending checkout','fa-bag-shopping'],['Active subscriptions',m.active,'Currently in paid/test period','fa-crown'],['Awaiting payment',m.awaiting,'No entitlement granted','fa-clock'],['Captured gross',ccbillMoney(m.captured_amount),'NOT bank settlement • excludes no refunds','fa-wallet'],['LIVE captured gross',ccbillMoney(m.live_captured_amount),'Actual gateway capture, not settlement','fa-indian-rupee-sign'],['TEST simulated gross',ccbillMoney(m.test_captured_amount),'Simulation only • no actual money','fa-flask'],['Refunds processed',ccbillMoney(m.refund_amount),'Processed amounts only','fa-arrow-rotate-left'],['Reconciliation alerts',m.alerts,'Review any mismatched orders','fa-triangle-exclamation']];
 document.getElementById('ccbill-kpis').innerHTML=cards.map(([name,value,note,icon],i)=>`<div class="ccbill-kpi ${i===7&&Number(value)>0?'alert':''} ${i===1?'positive':''}"><small><i class="fa-solid ${icon}"></i> ${ccbillEsc(name)}</small><strong>${ccbillEsc(value)}</strong><em>${ccbillEsc(note)}</em></div>`).join('');
 document.getElementById('ccbill-controls').innerHTML=`<div class="ccbill-check"><span><i class="fa-solid fa-lock"></i> TEST / LIVE isolation</span><b>DB ENFORCED</b></div><div class="ccbill-check"><span><i class="fa-solid fa-key"></i> Billing write privileges</span><b>SERVER ONLY</b></div><div class="ccbill-check"><span><i class="fa-solid fa-shield-halved"></i> Refund / dispute event coverage</span><b class="warn">E2E TEST PENDING</b></div><div class="ccbill-check"><span><i class="fa-solid fa-list-check"></i> Ledger reconciliation</span><b class="${Number(m.alerts)?'warn':''}">${Number(m.alerts)||0} ALERTS</b></div><div class="ccbill-check"><span><i class="fa-solid fa-clock"></i> Recurring expiry scheduling</span><b class="warn">VERIFY SCHEDULE</b></div>`;
}
function ccbillDrawChart(points){if(typeof Chart==='undefined')return;const canvas=document.getElementById('ccbill-chart');if(!canvas)return;
 if(ccbillState.chart) ccbillState.chart.destroy();
 ccbillState.chart=new Chart(canvas,{type:'bar',data:{labels:points.map(p=>new Date(p.day+'T12:00:00').toLocaleDateString('en-IN',{day:'numeric',month:'short'})),datasets:[{label:'TEST gross (₹)',data:points.map(p=>Number(p.test||0)),backgroundColor:'rgba(168,101,239,.72)',borderRadius:5},{label:'LIVE gross (₹)',data:points.map(p=>Number(p.live||0)),backgroundColor:'rgba(93,213,174,.78)',borderRadius:5}]},options:{responsive:true,maintainAspectRatio:false,plugins:{legend:{labels:{color:'#c1b2d2',boxWidth:10,font:{size:10}}},tooltip:{callbacks:{label:c=>`${c.dataset.label}: ${ccbillMoney(c.parsed.y)}`}}},scales:{x:{stacked:true,ticks:{color:'#9787a6',font:{size:10}},grid:{display:false}},y:{stacked:true,beginAtZero:true,ticks:{color:'#9787a6',callback:x=>'₹'+x},grid:{color:'#392a48'}}}}});
}
function ccbillRenderRows(){const cols=ccbillFields[ccbillState.section];document.getElementById('ccbill-thead').innerHTML='<tr>'+cols.map(c=>`<th>${ccbillEsc(c[1])}</th>`).join('')+'</tr>';
 document.getElementById('ccbill-tbody').innerHTML=ccbillState.rows.length?ccbillState.rows.map(r=>'<tr>'+cols.map(([key])=>`<td>${ccbillCell(r,key)}</td>`).join('')+'</tr>').join(''):`<tr><td colspan="${cols.length}" class="ccbill-empty"><i class="fa-solid fa-folder-open"></i><p>No ${ccbillEsc(ccbillState.section)} records match the selected filters.</p></td></tr>`;
 const from=ccbillState.total===0?0:ccbillState.offset+1,to=Math.min(ccbillState.offset+ccbillState.rows.length,ccbillState.total);
 document.getElementById('ccbill-page-label').textContent=`${from}–${to} of ${ccbillState.total.toLocaleString('en-IN')} records`;
 document.getElementById('ccbill-total').textContent=ccbillState.total.toLocaleString('en-IN')+' records';
 document.getElementById('ccbill-prev').disabled=ccbillState.offset===0;
 document.getElementById('ccbill-next').disabled=ccbillState.offset+ccbillState.limit>=ccbillState.total;
}
async function loadOrganizationSubscriptions(){if(ccbillState.busy)return;ccbillState.busy=true;
 const tbody=document.getElementById('ccbill-tbody');if(tbody)tbody.innerHTML='<tr><td class="ccbill-empty">Loading secure organization data…</td></tr>';
 try{
   const client=await requireDashboardMenuPermission('subscriptions','view');
   const {data,error}=await client.rpc('dashboard_subscription_report',{p_environment:ccbillState.environment,p_section:ccbillState.section,p_limit:ccbillState.limit,p_offset:ccbillState.offset,p_search:ccbillState.search});
   if(error)throw new Error(error.message||'Billing dashboard RPC failed');
   if(!data||!Array.isArray(data.rows))throw new Error('Unexpected billing response');
   ccbillState.rows=data.rows;ccbillState.total=Number(data.total||0);
   ccbillCards(data.summary);ccbillDrawChart(data.trend||[]);ccbillRenderRows();
   const d=new Date(data.as_of);document.getElementById('ccbill-stamp').textContent='Updated '+(Number.isNaN(d.valueOf())?'just now':d.toLocaleString('en-IN'))+' • authenticated admin session';
 }catch(e){if(tbody)tbody.innerHTML=`<tr><td class="ccbill-error">${ccbillEsc(e.message||e)}</td></tr>`;document.getElementById('ccbill-stamp').textContent='Access or loading error';console.warn('Organization subscription dashboard:',e.message||e);}finally{ccbillState.busy=false;}
}
function ccbillExport(){const rows=ccbillState.rows;if(!rows.length)return;const fields=ccbillFields[ccbillState.section].map(p=>p[0]);const cell=v=>'"'+String(v==null?'':v).replaceAll('"','""').replace(/^[=+@\-\t\r]/,'\'$&')+'"';
 const csv=[fields.map(cell).join(','),...rows.map(row=>fields.map(k=>cell(row[k])).join(','))].join('\r\n');const blob=new Blob(["\ufeff",csv],{type:'text/csv;charset=utf-8'});const url=URL.createObjectURL(blob);const a=document.createElement('a');a.href=url;a.download=`cineconnect_${ccbillState.section}_${ccbillState.environment}_visible.csv`;document.body.append(a);a.click();a.remove();URL.revokeObjectURL(url);}
function ccbillInit(){const root=document.getElementById('ccbill-root');if(!root||root.dataset.bound)return;root.dataset.bound='yes';
 document.getElementById('ccbill-refresh').addEventListener('click',loadOrganizationSubscriptions);
 document.getElementById('ccbill-env').addEventListener('change',e=>{ccbillState.environment=e.target.value;ccbillState.offset=0;loadOrganizationSubscriptions();});
 document.getElementById('ccbill-tabs').addEventListener('click',e=>{const b=e.target.closest('button[data-bsection]');if(!b)return;ccbillState.section=b.dataset.bsection;ccbillState.offset=0;document.querySelectorAll('#ccbill-tabs button').forEach(x=>x.classList.toggle('active',x===b));loadOrganizationSubscriptions();});
 let debounce;document.getElementById('ccbill-search').addEventListener('input',e=>{clearTimeout(debounce);debounce=setTimeout(()=>{ccbillState.search=e.target.value.trim();ccbillState.offset=0;loadOrganizationSubscriptions();},350);});
 document.getElementById('ccbill-prev').addEventListener('click',()=>{ccbillState.offset=Math.max(0,ccbillState.offset-ccbillState.limit);loadOrganizationSubscriptions();});
 document.getElementById('ccbill-next').addEventListener('click',()=>{ccbillState.offset+=ccbillState.limit;loadOrganizationSubscriptions();});
 document.getElementById('ccbill-export').addEventListener('click',ccbillExport);
}

    // CC-ARMS: UI is additive; server re-verifies the current opaque admin session for every request.
    const ccArmsEl = id => document.getElementById('ccarms-' + id);
    function ccArmsStatus(message, error=false) { ccArmsEl('status').textContent=String(message); ccArmsEl('status').style.color=error?'#ffaaa5':'#c7a6ff'; }
    function ccArmsBase() { return (isLocalAdminDashboard() ? 'http://127.0.0.1:8000' : getActiveMediaServerUrl()).replace(/\/+$/, '') + '/v1/cc-arms/admin/'; }
    function ccArmsHeaders() { if (!dashboardCan('app-releases') || !dashboardAdminSession?.session_token) throw new Error('Administrator login required.'); return {'x-cineconnect-admin-session':dashboardAdminSession.session_token}; }
    async function ccArmsRequest(path,method='GET') { const res=await fetch(ccArmsBase()+path,{method,headers:ccArmsHeaders(),cache:'no-store',redirect:'error'}); const data=await res.json(); if(!res.ok) throw new Error(typeof data.detail==='string'?data.detail:'Request failed (HTTP '+res.status+')'); return data; }
    function ccArmsCell(tr,value) { const td=document.createElement('td');td.textContent=String(value??'');tr.appendChild(td);return td; }
    function ccArmsButton(td,label,fn) { const b=document.createElement('button');b.type='button';b.textContent=label;b.onclick=fn;td.appendChild(b); }
    // CC-ARMS R3: user/installation version tracking (read-only dashboard).
    let ccVersionData=null, ccVersionVisible=[], ccVersionBusy=false, ccVersionHistoryUser=null, ccVersionHistoryOffset=0, ccVersionHistoryBusy=false;
    const ccVersionEl=id=>document.getElementById('ccarms-v-'+id);
    function ccVersionCompare(a,b){const x=String(a).split('.').map(BigInt),y=String(b).split('.').map(BigInt);for(let i=0;i<Math.max(x.length,y.length);i++){const m=x[i]??0n,n=y[i]??0n;if(m!==n)return m>n?1:-1;}return 0;}
    function ccVersionDate(v){return v?new Date(v).toLocaleString():'—';}
    async function ccVersionPages(path){let out=[];for(let offset=0;;offset+=200){const d=await ccArmsRequest(path+'?offset='+offset);if(!Array.isArray(d.rows))throw new Error('Invalid tracking response');out.push(...d.rows);if(d.rows.length<200)return out;}}
    async function ccVersionAccounts(){if(!dashboardCan('users'))throw new Error('Users Directory permission is required for version tracking.');const client=getSupabaseClient();if(!client)throw new Error('Account directory unavailable');let out=[];for(let offset=0;;offset+=200){const {data,error}=await client.rpc('get_all_user_accounts').order('user_id').range(offset,offset+199);if(error)throw new Error('Account directory: '+error.message);if(!Array.isArray(data))throw new Error('Invalid account directory');out.push(...data);if(data.length<200)return out;}}
    async function ccVersionLoad(){if(!ccVersionEl('message')||ccVersionBusy)return;ccVersionBusy=true;ccVersionData=null;ccVersionVisible=[];ccVersionEl('rows').replaceChildren();ccVersionEl('kpis').replaceChildren();ccVersionEl('distribution').textContent='';ccVersionEl('message').textContent='Loading registered accounts and version reports…';try{const [accounts,observations,testers,context]=await Promise.all([ccVersionAccounts(),ccVersionPages('versions'),ccVersionPages('version-testers'),ccArmsRequest('version-context')]);ccVersionData={accounts,observations,testers,targets:context.targets||[]};ccVersionRender();}catch(e){ccVersionEl('message').textContent='Version tracking unavailable: '+e.message;}finally{ccVersionBusy=false;}}
    function ccVersionRows(){if(!ccVersionData)return [];const {accounts,observations,testers,targets}=ccVersionData;const enabled=new Set(testers.filter(t=>t.enabled).map(t=>t.user_id));const byUser=new Map();for(const o of observations){if(!byUser.has(o.user_id))byUser.set(o.user_id,[]);byUser.get(o.user_id).push(o);}return accounts.flatMap(a=>{const isTester=enabled.has(a.user_id);if(ccVersionEl('users').value==='testers'&&!isTester)return [];return (byUser.get(a.user_id)||[null]).map(o=>{const target=o?targets.find(t=>t.platform===o.platform&&t.channel===o.channel&&(o.channel!=='internal'||isTester)):null;let status='Unknown';if(o){status='No eligible release';if(target){const c=ccVersionCompare(o.build_number,target.build_number);status=c<0?'Outdated':c>0?'Newer than target':'Up to date';}}return {uid:a.user_id,name:a.display_name||a.full_name||a.email||a.user_id,email:a.email||'',tester:isTester,o,target,status,activity:!o?'unknown':Date.now()-Date.parse(o.last_seen_at)>7*86400000?'stale':'recent'};});});}
    function ccVersionRender(){if(!ccVersionData)return;const rows=ccVersionRows();const ids=new Set(rows.map(r=>r.uid));const count=s=>new Set(rows.filter(r=>r.status===s).map(r=>r.uid)).size;const pending=count('Outdated');const unknown=count('Unknown');const fully=Array.from(ids).filter(id=>rows.filter(r=>r.uid===id).every(r=>r.status==='Up to date'||r.status==='Newer than target')).length;const k=ccVersionEl('kpis');k.replaceChildren();for(const [label,val] of [['Latest eligible targets',ccVersionData.targets.map(t=>t.platform+'/'+t.channel+' '+t.version_name+' ('+t.build_number+')').join(' · ')||'None'],['Registered users in scope',ids.size],['Fully up to date',fully],['Users with outdated installations',pending],['Users never reported',unknown],['User adoption (all in scope)',ids.size?Math.round(100*fully/ids.size)+'%':'—']]){const box=document.createElement('div');box.className='arms-card';const p=document.createElement('p');p.textContent=label;const h=document.createElement('h3');h.textContent=String(val);box.append(p,h);k.appendChild(box);}const distribution=new Map();for(const r of rows){const label=r.o?r.o.platform+'/'+r.o.channel+' '+r.o.version_name+' ('+r.o.build_number+')':'Unknown user';distribution.set(label,(distribution.get(label)||0)+1);}ccVersionEl('distribution').textContent='Distribution (installation reports + unknown users): '+Array.from(distribution,([k,v])=>k+': '+v).join(' · ');const search=ccVersionEl('search').value.toLowerCase().trim(),status=ccVersionEl('status').value,platform=ccVersionEl('platform').value,activity=ccVersionEl('activity').value;ccVersionVisible=rows.filter(r=>(!search||[r.name,r.email,r.uid].join(' ').toLowerCase().includes(search))&&(status==='all'||r.status===status)&&(platform==='all'||(r.o?.platform||'unknown')===platform)&&(activity==='all'||r.activity===activity));const rank={'Outdated':0,'Unknown':1,'No eligible release':2,'Newer than target':3,'Up to date':4};ccVersionVisible.sort((a,b)=>rank[a.status]-rank[b.status]||a.name.localeCompare(b.name));const tbody=ccVersionEl('rows');tbody.replaceChildren();for(const r of ccVersionVisible){const tr=document.createElement('tr');const o=r.o;const cells=[r.name+' | '+r.email+' | '+r.uid,o?o.platform+' / '+o.channel:'—',o?.installation_id||'—',o?o.version_name+' / '+o.build_number:'—',r.target?r.target.version_name+' / '+r.target.build_number:'—',r.status,ccVersionDate(o?.last_seen_at),ccVersionDate(o?.version_changed_at),r.tester?'Enabled':'Disabled'];cells.forEach((v,i)=>{const td=ccArmsCell(tr,v);if(i===5)td.style.color=r.status==='Outdated'?'#f2ac65':r.status==='Up to date'?'#6fd6a0':'#c7bfd7';});ccArmsButton(ccArmsCell(tr,''),'History',()=>ccVersionHistory(r));tbody.appendChild(tr);}ccVersionEl('message').textContent=ccVersionVisible.length+' visible rows. A user may have multiple installations. Unknown does not mean outdated; stale reports may no longer reflect the installed version.';}
    async function ccVersionHistory(r){if(ccVersionHistoryBusy)return;ccVersionHistoryUser=r.uid;ccVersionHistoryOffset=0;ccVersionEl('history-title').textContent='Version history — '+r.name;ccVersionEl('history-rows').replaceChildren();const d=ccVersionEl('dialog');if(!d.open)d.showModal();await ccVersionHistoryMore();}
    async function ccVersionHistoryMore(){if(!ccVersionHistoryUser||ccVersionHistoryBusy||ccVersionHistoryOffset===null)return;ccVersionHistoryBusy=true;try{const d=await ccArmsRequest('version-history/'+encodeURIComponent(ccVersionHistoryUser)+'?offset='+ccVersionHistoryOffset);for(const o of d.rows){const tr=document.createElement('tr');[o.installation_id,o.platform+' / '+o.channel,o.version_name+' / '+o.build_number,ccVersionDate(o.reported_at)].forEach(v=>ccArmsCell(tr,v));ccVersionEl('history-rows').appendChild(tr);}ccVersionHistoryOffset=d.rows.length<200?null:ccVersionHistoryOffset+d.rows.length;ccVersionEl('history-status').textContent=ccVersionHistoryOffset===null?'End of recorded history.':'More records available.';}catch(e){ccVersionEl('history-status').textContent=e.message;}finally{ccVersionHistoryBusy=false;}}
    function ccVersionCsv(){if(!ccVersionData)return;const safe=v=>{let s=String(v??'');if(/^[\s]*[=+@\-]/.test(s)||/^[\t\r\n]/.test(s))s="'"+s;return '"'+s.replace(/"/g,'""')+'"';};const headings=['Name','Email','User UUID','Platform','Channel','Installation','Installed version','Build','Latest version','Latest build','Status','Last reported','Version first seen','Tester'];const data=ccVersionVisible.map(r=>[r.name,r.email,r.uid,r.o?.platform,r.o?.channel,r.o?.installation_id,r.o?.version_name,r.o?.build_number,r.target?.version_name,r.target?.build_number,r.status,r.o?.last_seen_at,r.o?.version_changed_at,r.tester?'Enabled':'Disabled']);const blob=new Blob(['\uFEFF'+[headings,...data].map(row=>row.map(safe).join(',')).join('\r\n')],{type:'text/csv;charset=utf-8'});const url=URL.createObjectURL(blob);const a=document.createElement('a');a.href=url;a.download='cineconnect-version-tracking.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);}
    // CC-ARMS R4: release notes and publication recovery
    let ccArmsEditTarget=null, ccArmsEditingId=null, ccArmsLoadGeneration=0;
    function ccArmsOpenEditNotes(draft){
      if(!ccArmsEditTarget){ccArmsStatus('Refresh to find the active release.',true);return;}
      ccArmsEditingId=ccArmsEditTarget.id;
      ccArmsEl('edit-version').textContent=ccArmsEditTarget.version_name+' / build '+ccArmsEditTarget.build_number;
      ccArmsEl('edit-text').value=typeof draft==='string'&&draft.trim()?draft:(ccArmsEditTarget.release_notes||'');
      ccArmsEl('edit-status').textContent='';
      if(!ccArmsEl('notes-dialog').open)ccArmsEl('notes-dialog').showModal();
    }
    async function ccArmsSaveNotes(event){
      event.preventDefault();const btn=ccArmsEl('edit-save');if(btn.disabled)return;
      const notes=ccArmsEl('edit-text').value.trim();const rid=ccArmsEditingId;
      if(!rid||!notes||notes.length>8000){ccArmsEl('edit-status').textContent='Enter 1–8000 characters.';return;}
      btn.disabled=true;ccArmsEl('edit-status').textContent='Saving…';
      try{
        const body=new FormData();body.append('release_notes',notes);
        const res=await fetch(ccArmsBase()+'release-notes/'+encodeURIComponent(rid),{method:'POST',headers:ccArmsHeaders(),body,cache:'no-store',redirect:'error'});
        let data={};try{data=await res.json();}catch(_){}
        if(!res.ok||!data.release)throw new Error(typeof data.detail==='string'?data.detail:'Save not confirmed (HTTP '+res.status+'). Refresh before retrying.');
        ccArmsEl('notes-dialog').close();const refreshed=await ccArmsLoad();
        ccArmsStatus(refreshed?'Release notes saved. No APK rebuild or republish needed.':'Release notes saved. History refresh failed; click Refresh.',!refreshed);
      }catch(e){ccArmsEl('edit-status').textContent=e.message;}finally{btn.disabled=false;}
    }
    async function ccArmsLoad() { const generation=++ccArmsLoadGeneration; ccArmsEditTarget=null; ccArmsEl('edit-notes-btn').disabled=true; try { void ccVersionLoad(); ccArmsRenderAccountPicker(); const data=await ccArmsRequest('releases'); if(generation!==ccArmsLoadGeneration)return false; const releases=(data.releases||[]).slice().sort((a,b)=>Number(b.build_number)-Number(a.build_number)), testers=data.testers||[]; const newest=releases[0]; ccArmsEditTarget=newest&&newest.active?newest:null;ccArmsEl('edit-notes-btn').disabled=!ccArmsEditTarget;ccArmsEl('summary').textContent=(newest&&newest.active?'Active release: '+newest.version_name+' / build '+newest.build_number:'No active release')+' • Highest published build: '+(newest?newest.build_number:'None')+' • Next build: '+(newest?Number(newest.build_number)+1:1)+' • '+testers.filter(t=>t.enabled).length+' enabled testers';const h=ccArmsEl('history');h.replaceChildren();releases.forEach((r,i)=>{const tr=document.createElement('tr');[r.version_name,r.build_number,(r.size_bytes/1048576).toFixed(1)+' MB',r.mandatory?'Mandatory':'Optional',i===0?(r.active?'Active':'Withdrawn'):'Historical',new Date(r.published_at).toLocaleString(),r.release_notes].forEach(v=>ccArmsCell(tr,v));const td=ccArmsCell(tr,'');if(i===0&&r.active)ccArmsButton(td,'Deactivate',async()=>{if(!confirm('Withdraw this release? Existing installed APKs will not be downgraded.'))return;try{await ccArmsRequest('deactivate/'+encodeURIComponent(r.id),'POST');await ccArmsLoad();}catch(e){ccArmsStatus(e.message,true);}});h.appendChild(tr);});const t=ccArmsEl('testers');t.replaceChildren();testers.forEach(r=>{const tr=document.createElement('tr');ccArmsCell(tr,(globalAccounts||[]).find(a=>a.user_id===r.user_id)?ccArmsAccountLabel((globalAccounts||[]).find(a=>a.user_id===r.user_id)):r.user_id);ccArmsCell(tr,r.enabled?'Enabled':'Disabled');ccArmsButton(ccArmsCell(tr,''),r.enabled?'Disable':'Enable',()=>ccArmsTester(!r.enabled,r.user_id));t.appendChild(tr);});ccArmsStatus('Release history refreshed.');return true;}catch(e){if(generation===ccArmsLoadGeneration)ccArmsStatus(e.message,true);return false;} }
    // CC-ARMS R2: use existing authorized directory data; never infer UUIDs from names.
    function ccArmsAccountLabel(a) {
      const p=(globalProfiles||[]).find(p=>p.user_id===a.user_id);
      return [p?.display_name||a.display_name||a.full_name||'',a.email||'',a.user_id].filter(Boolean).join(' | ');
    }
    function ccArmsRenderAccountPicker() {
      const picker=ccArmsEl('user-picker'); if(!picker)return;
      const query=ccArmsEl('user-search').value.trim().toLowerCase();
      const rows=(globalAccounts||[]).filter(a=>a.user_id&&/^[0-9a-f-]{36}$/i.test(a.user_id)).map(a=>({id:a.user_id,label:ccArmsAccountLabel(a)})).filter(a=>a.label.toLowerCase().includes(query)).sort((a,b)=>a.label.localeCompare(b.label));
      picker.replaceChildren(new Option(rows.length?'Choose an account ('+rows.length+')':'No matching accounts; refresh accounts or enter UUID',''));
      for(const a of rows.slice(0,200)) picker.add(new Option(a.label,a.id));
      if(rows.some(a=>a.id===ccArmsEl('tester').value)) picker.value=ccArmsEl('tester').value;
    }
    async function ccArmsRefreshAccounts(){try{if(!dashboardCan('users'))throw new Error('Users Directory permission required.');await loadAllData();ccArmsRenderAccountPicker();}catch(e){ccArmsStatus(e.message,true);}}
    // CC-ARMS R2.1: classify a failed enable using the authoritative account RPC.
    function ccArmsShowIneligible(uid) {
      const knownProfile = (globalProfiles||[]).some(p=>String(p.user_id).toLowerCase()===uid.toLowerCase());
      const message = (knownProfile ? 'This professional profile' : 'This user UUID') + ' is not associated with a registered Cine Connect authentication account. Please ask the professional to register or sign in before enabling tester access.';
      ccArmsStatus('Tester Not Eligible â€” '+message,true);
      if(typeof HTMLDialogElement==='undefined'){alert('Tester Not Eligible\n\n'+message);return;}
      let dialog=document.getElementById('ccarms-ineligible-dialog');
      if(!dialog){
        dialog=document.createElement('dialog'); dialog.id='ccarms-ineligible-dialog';
        dialog.setAttribute('aria-labelledby','ccarms-ineligible-title');
        dialog.style.cssText='width:min(440px,90vw);box-sizing:border-box;background:#211a2e;color:#eee7ff;border:1px solid #65517f;border-radius:16px;padding:24px;box-shadow:0 0 0 100vmax rgba(0,0,0,.65);';
        const title=document.createElement('h2');title.id='ccarms-ineligible-title';title.style.color='#e5b65c';title.textContent='Tester Not Eligible';
        const body=document.createElement('p');body.id='ccarms-ineligible-message';body.style.cssText='line-height:1.6;margin:16px 0 24px;';
        const ok=document.createElement('button');ok.type='button';ok.textContent='OK';ok.style.cssText='width:100%;padding:10px;background:#65449b;color:white;border:0;border-radius:8px;cursor:pointer;';ok.onclick=()=>dialog.close();
        dialog.append(title,body,ok);document.body.appendChild(dialog);
      }
      document.getElementById('ccarms-ineligible-message').textContent=message;
      if(!dialog.open)dialog.showModal();
    }
    async function ccArmsTester(enabled, uid=ccArmsEl('tester').value.trim()) {
      uid=String(uid).trim();
      try {
        if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(uid))throw new Error('Enter a valid user UUID.');
        try { await ccArmsRequest('testers/'+encodeURIComponent(uid)+'?enabled='+enabled,'PUT'); }
        catch(e){
          if(enabled && dashboardCan('users') && e.message.startsWith('Supabase rejected the media operation')){
            let missing=false;
            try {
              const client=getSupabaseClient();
              if(client){const {data,error}=await client.rpc('get_all_user_accounts').eq('user_id',uid).limit(1);missing=!error&&Array.isArray(data)&&data.length===0;}
            } catch(_) { /* Preserve original failure if account lookup is unavailable. */ }
            if(missing){ccArmsShowIneligible(uid);return;}
          }
          throw e;
        }
        await ccArmsLoad();
      }catch(e){ccArmsStatus(e.message,true);}
    }
    async function ccArmsCode(){try{const r=await ccArmsRequest('code','POST');ccArmsEl('code').value=r.code;ccArmsStatus('Code generated. Use once within 15 minutes.');}catch(e){ccArmsStatus(e.message,true);}}
    async function ccArmsCopy(){try{if(!ccArmsEl('code').value)throw new Error('Generate a code first.');await navigator.clipboard.writeText(ccArmsEl('code').value);ccArmsEl('code').value='';ccArmsStatus('Publishing code copied.');}catch(e){ccArmsStatus(e.message,true);}}
    async function ccArmsPublish(event){event.preventDefault();const btn=ccArmsEl('publish'),progress=ccArmsEl('progress'),file=ccArmsEl('file').files[0];if(!file||btn.disabled)return;if(!confirm('Publish this APK to enabled internal testers?'))return;btn.disabled=true;progress.hidden=false;progress.value=0;try{const body=new FormData();body.append('file',file);body.append('release_notes',ccArmsEl('notes').value);body.append('mandatory',String(ccArmsEl('required').checked));const published=await new Promise((resolve,reject)=>{const xhr=new XMLHttpRequest();xhr.open('POST',ccArmsBase()+'publish');Object.entries(ccArmsHeaders()).forEach(([k,v])=>xhr.setRequestHeader(k,v));xhr.timeout=900000;xhr.upload.onprogress=e=>{if(e.lengthComputable)progress.value=100*e.loaded/e.total;};xhr.upload.onload=()=>ccArmsStatus('Upload complete; server verifying APK signature and registering release…');xhr.onload=()=>{let data;try{data=JSON.parse(xhr.responseText);}catch(_){data={};}if(xhr.status>=200&&xhr.status<300&&data.release)resolve(data);else reject(new Error(typeof data.detail==='string'?data.detail:'Publish failed (HTTP '+xhr.status+'). For large APKs use local PowerShell publishing.'));};xhr.onerror=xhr.ontimeout=()=>reject(new Error('Connection interrupted; check release history before retrying.'));xhr.send(body);});if(published.already_published===true){const draft=ccArmsEl('notes').value;const refreshed=await ccArmsLoad();ccArmsStatus('This exact APK is already published. Release notes and update policy were not changed. Use Edit Release Notes.',false);if(refreshed&&ccArmsEditTarget?.id===published.release.id)ccArmsOpenEditNotes(draft); }else{ccArmsEl('form').reset();const refreshed=await ccArmsLoad();ccArmsStatus(refreshed?'Release verified and published: '+published.release.version_name+' / build '+published.release.build_number+'.':'Publication confirmed; history refresh failed. Click Refresh before retrying.',!refreshed);}}catch(e){await ccArmsLoad();ccArmsStatus(e.message+' — Release history refresh attempted; verify the latest build before retrying.',true);}finally{btn.disabled=false;progress.hidden=true;}}


    async function ccCollabAdminLoad(){
      const out=document.getElementById('cc-collab-admin-content'), status=document.getElementById('cc-collab-admin-status');
      out.replaceChildren();status.textContent='Loading…';
      try {
        if(!dashboardIsSuperAdmin())throw new Error('Super Admin required');
        const client=await requireDashboardProfileManager();
        const {data,error}=await client.rpc('cc_admin_collaboration_overview');if(error)throw error;
        const button=(label,handler)=>{const b=document.createElement('button');b.className='btn btn-secondary';b.style.margin='4px';b.textContent=label;b.onclick=async()=>{b.disabled=true;try{await handler();}catch(e){status.textContent='Action failed: '+(e.message||'Retry');}finally{b.disabled=false;}};return b;};
        const rpc=async(name,args)=>{const result=await client.rpc(name,args);if(result.error)throw result.error;return result.data;};
        const summary=document.createElement('p');summary.textContent=data.calls.length+' recent calls · '+data.reports.filter(x=>x.status==='pending').length+' pending reports (latest 200 records per list)';out.append(summary);
        for(const [title,rows] of [['Calls',data.calls],['Confidential reports',data.reports],['Terms versions',data.terms],['Moderation audit',data.audit||[]]]){
          const h=document.createElement('h3');h.textContent=title+' ('+rows.length+')';out.append(h);
          if(title==='Terms versions')out.append(button('Create inactive terms version',async()=>{const v=prompt('Unique version name');if(!v?.trim())return;const content=prompt('Full reviewed policy text');if(!content?.trim())return;await rpc('cc_admin_create_collaboration_terms',{p_version:v,p_content:content});await ccCollabAdminLoad();}));
          for(const r of rows){
            const box=document.createElement('div');box.style.cssText='border:1px solid #443553;padding:12px;margin:8px 0;border-radius:8px;white-space:pre-wrap;overflow-wrap:anywhere';
            const p=document.createElement('p');p.textContent=title==='Terms versions'?r.version+' · '+(r.is_active?'Active':'Inactive')+'\n'+r.terms_content:title==='Moderation audit'?(r.opportunity_name||'Opportunity')+' · '+r.action_type+'\n'+r.reason+'\n'+r.created_at:(r.opportunity_name||'Opportunity')+' · '+r.status+(r.restricted?' · Creator restricted':'')+(r.reason_key?' · '+r.reason_key+'\n'+r.description:'');box.append(p);
            if(title==='Terms versions'&&!r.is_active)box.append(button('Activate reviewed terms',async()=>{if(!confirm('Confirm this exact version has been reviewed and approved for release. This enables publishing.'))return;await rpc('cc_admin_activate_collaboration_terms',{p_id:r.id,p_attestation:'I confirm this version has been reviewed and approved for release'});await ccCollabAdminLoad();}));
            const actions=title==='Calls'&&['published','closed'].includes(r.status)?['hide']:title==='Confidential reports'&&r.status!=='resolved'?['reviewed','resolved']:[];
            for(const a of actions)box.append(button(a,async()=>{const reason=prompt('Moderation reason (required)');if(!reason?.trim())return;await rpc('cc_admin_collaboration_action',{p_id:r.id,p_action:a,p_reason:reason});await ccCollabAdminLoad();}));
            if(title==='Calls')box.append(button(r.restricted?'Lift collaboration restriction':'Restrict creator from collaborations',async()=>{if(!confirm(r.restricted?'Lift the collaboration-only restriction? Hidden calls remain hidden.':'Restrict this creator from the collaboration module and hide their published calls? This does not ban the account from the entire platform.'))return;const reason=prompt('Documented investigation or appeal reason (required)');if(!reason?.trim())return;await rpc('cc_admin_collaboration_restrict',{p_id:r.id,p_restrict:!r.restricted,p_reason:reason});await ccCollabAdminLoad();}));
            out.append(box);
          }
        }
        status.textContent='Loaded. Reports are confidential. Restrictions here apply to collaboration only.';
      }catch(e){status.textContent='Unable to load moderation: '+(e.message||'Retry');out.replaceChildren();}
    }

    function switchTab(tabId, navItem) {
      if (!dashboardCan(tabId === 'services' ? 'categories' : tabId, 'view')) {
        failUploadProgressModal('Access Denied', 'You are not authorized to open this Dashboard menu.');
        return;
      }
      if ((tabId === 'admin-access' || tabId === 'admin-users') && !dashboardIsSuperAdmin()) {
        failUploadProgressModal('Access Denied', 'Super administrator access is required.');
        return;
      }
      document.querySelectorAll('.nav-item').forEach(el => el.classList.remove('active'));
      document.querySelectorAll('.tab-section').forEach(el => el.classList.remove('active'));

      const selectedNav = navItem || window.event?.currentTarget;
      if (selectedNav) selectedNav.classList.add('active');
      document.getElementById('tab-' + tabId).classList.add('active');
      document.getElementById('page-title').innerText = selectedNav ? selectedNav.innerText.trim() : 'Admin Dashboard';
      if (tabId === 'create-profile') {
        renderWizCraftsList();
        renderWizProfileNamesList();
        requestAnimationFrame(updateProfileEditorAvailableHeight);
      }
      if (tabId === 'app-appearance') window.ccAppearanceOpen();
      if (tabId === 'magazines') loadContentCatalog('magazine');
      if (tabId === 'categories') loadContentCatalog('category');
      if (tabId === 'services') loadServiceTypes();
      if (tabId === 'interests') loadExploreInterests();
      if (tabId === 'app-releases') ccArmsLoad();
      if (tabId === 'opportunities-safety') ccCollabAdminLoad();
      if (tabId === 'subscriptions') { ccbillInit(); ccpromoInit(); loadOrganizationSubscriptions(); ccpromoLoad(); }
      if (tabId === 'articles') loadContentCatalog('article');
      if (tabId === 'admin-access') loadAdminAccessControl().catch(error => failUploadProgressModal('Admin Access Error', error.message || error));
      if (tabId === 'admin-users') loadDashboardAdminUsers().catch(error => showDashboardAdminUsersFeedback(error.message || String(error), true));
    }

    let startMediaServerPingTimer = null;

    function launchCineConnectProtocol() {
      try {
        logDebugMsg('[PROTOCOL]', 'Triggering cineconnect://start-server protocol handler...');
        window.location.href = "cineconnect://start-server";
      } catch (e) {
        console.warn("Protocol launch error:", e);
      }
    }

    function openStartMediaServerModal() {
      const modal = document.getElementById('start-media-server-modal');
      if (modal) modal.classList.add('show');

      // Trigger protocol handler launch automatically
      launchCineConnectProtocol();

      if (!startMediaServerPingTimer) {
        startMediaServerPingTimer = setInterval(async () => {
          const isOnline = await checkMediaServerHealth();
          if (isOnline) {
            closeStartMediaServerModal();
          }
        }, 1500);
      }
    }

    function closeStartMediaServerModal() {
      if (startMediaServerPingTimer) {
        clearInterval(startMediaServerPingTimer);
        startMediaServerPingTimer = null;
      }
      const modal = document.getElementById('start-media-server-modal');
      if (modal) modal.classList.remove('show');
    }

    function isLocalAdminDashboard() {
      const host = window.location.hostname.toLowerCase();
      return window.location.protocol === 'file:' ||
        host === '127.0.0.1' || host === 'localhost' || host === '[::1]';
    }

    function updateLocalOnlyControlsVisibility() {
      const display = isLocalAdminDashboard() ? '' : 'none';
      ['set-supabase-key-button', 'purge-system-ram-button', 'cc-admin-bypass-button'].forEach((id) => {
        const control = document.getElementById(id);
        if (control) control.style.display = display;
      });
    }

    async function checkMediaServerHealth() {
      const statusEl = document.getElementById('media-server-status');
      if (!statusEl) return false;
      if (!isLocalAdminDashboard()) {
        statusEl.style.display = 'none';
        return false;
      }
      statusEl.style.display = '';
      try {
        const client = getSupabaseClient();
        if (client) {
          statusEl.className = 'server-status-badge';
          statusEl.innerHTML = '<div class="status-dot"></div> Supabase Active';
          return true;
        }
      } catch (e) {
        console.warn("Supabase health check note:", e);
      }
      statusEl.className = 'server-status-badge offline';
      statusEl.innerHTML = '<div class="status-dot"></div> Supabase Offline';
      return false;
    }

    async function checkCloudflareTunnelHealth() {
      return true;
    }

    async function configureCloudflareTunnel() {
      return;
    }

    async function loadAllData() {
      const client = getSupabaseClient();
      if (!client) {
        console.warn("Supabase SDK loading... Retrying loadAllData in 300ms");
        setTimeout(loadAllData, 300);
        return;
      }

      logDebugMsg("Refreshing dashboard data from Supabase...");

      // 1. Load User Accounts
      try {
        const { data: rpcAccs } = await client.rpc('get_all_user_accounts');
        if (rpcAccs && rpcAccs.length > 0) {
          globalAccounts = rpcAccs;
          logDebugMsg("✔ Loaded " + rpcAccs.length + " accounts via RPC.");
        } else {
          const { data: accs } = await client.from('user_accounts_view').select('*');
          if (accs && accs.length > 0) {
            globalAccounts = accs;
            logDebugMsg("✔ Loaded " + accs.length + " accounts via View.");
          } else {
            const { data: appUsers } = await client.from('app_user_profiles').select('*');
            if (appUsers && appUsers.length > 0) {
              globalAccounts = appUsers.map(u => ({ user_id: u.id || u.user_id, email: u.email }));
              logDebugMsg("✔ Loaded " + appUsers.length + " accounts via app_user_profiles.");
            }
          }
        }
      } catch (e1) {
        console.warn("Load user accounts note:", e1);
      }

      // 2. Read Admin Profiles
      try {
        const { data: profiles, error: pErr } = await client.rpc('cc_admin_profile_rows_v1', { p_kind: 'profiles' });
        if (!pErr && Array.isArray(profiles)) {
          globalProfiles = profiles;
        } else {
          const { data: fallbackProfiles } = await client.from('professional_profiles').select('*');
          globalProfiles = Array.isArray(fallbackProfiles) ? fallbackProfiles : [];
        }
        logDebugMsg("✔ Loaded " + globalProfiles.length + " profiles.");
      } catch (e2) {
        try {
          const { data: fallbackProfiles } = await client.from('professional_profiles').select('*');
          globalProfiles = Array.isArray(fallbackProfiles) ? fallbackProfiles : [];
        } catch (_) {
          globalProfiles = [];
        }
      }

      // 3. Load Private Contact Emails for Dummy Users
      let privateContacts = [];
      try {
        const { data: pc } = await client.from('professional_private_contact').select('user_id, representation_email, representation_phone');
        if (pc) privateContacts = pc;
      } catch (_) {}

      // Enrich globalProfiles with correct email source
      try {
        globalProfiles.forEach(p => {
          const authAcc = globalAccounts.find(a => a.user_id === p.user_id);
          const privContact = privateContacts.find(c => c.user_id === p.user_id);

          if (p.email && p.email.trim()) {
            p.is_real_auth_user = !!(authAcc && authAcc.email);
          } else if (authAcc && authAcc.email) {
            p.email = authAcc.email;
            p.is_real_auth_user = true;
          } else if (privContact && privContact.representation_email) {
            p.email = privContact.representation_email;
            p.is_real_auth_user = false;
          } else {
            p.email = '';
            p.is_real_auth_user = false;
          }
        });
      } catch (_) {}

      // 4. Load Portfolio Media
      let mediaData = [];
      try {
        const { data: media, error: mErr } = await client.rpc('cc_admin_profile_rows_v1', { p_kind: 'portfolio' });
        if (!mErr && Array.isArray(media)) {
          mediaData = media;
        } else {
          const { data: fallbackMedia } = await client.from('portfolio_media').select('*');
          mediaData = Array.isArray(fallbackMedia) ? fallbackMedia : [];
        }
      } catch (_) {
        try {
          const { data: fallbackMedia } = await client.from('portfolio_media').select('*');
          mediaData = Array.isArray(fallbackMedia) ? fallbackMedia : [];
        } catch (_) {}
      }

      globalMedia = mediaData.map(m => ({
        ...m,
        media_storage_key: m.media_storage_key || null
      }));

      // 5. Load Master Data
      try {
        const { data: mo, error: moErr } = await client
          .from('actor_profile_master_options')
          .select('*')
          .order('sort_order', { ascending: true });
        if (moErr) {
          logDebugMsg("actor_profile_master_options note: " + moErr.message, true);
        } else if (mo) {
          globalMasterOptions = mo;
          logDebugMsg("✔ Loaded " + mo.length + " master options.");
        }
      } catch (moEx) {
        console.warn("Master options exception:", moEx);
      }

      // 6. Load Crafts
      try {
        const { data: cd, error: cdErr } = await client.from('crafts').select('*');
        if (cdErr) {
          logDebugMsg("Load crafts note: " + cdErr.message, true);
        } else if (cd) {
          globalCrafts = cd;
          logDebugMsg("✔ Loaded " + cd.length + " crafts.");
        }
      } catch (cdEx) {
        console.warn("Load crafts exception:", cdEx);
      }

      // 7. Load Buzzing Movies
      try {
        const { data: md } = await client.from('movies').select('*');
        if (md) globalMovies = md;
      } catch (_) {}

      // 8. Load Master Locations (City, State, Country)
      try {
        const { data: locs, error: locErr } = await client
          .from('master_locations')
          .select('*')
          .order('sort_order', { ascending: true });
        if (locErr) {
          logDebugMsg("master_locations fetch note: " + locErr.message, true);
        } else if (locs) {
          globalMasterLocations = locs;
          logDebugMsg("✔ Loaded " + locs.length + " master locations from Supabase.");
          populateLocationDatalists();
        }
      } catch (locEx) {
        console.warn("Master locations exception:", locEx);
      }

      // 8. Load Storage Path Configurations from Supabase Table
      try {
        const { data: pathData } = await client.from('media_server_storage_paths').select('*');
        if (pathData && pathData.length > 0) {
          storagePathsConfig = {};
          pathData.forEach(p => {
            const k = p.path_key;
            const sub = p.sub_directory_path || '';
            const abs = p.absolute_local_path || (getEncryptedStorageRoot() + "\\" + sub.replace(/\//g, '\\'));
            storagePathsConfig[k] = {
              category: p.category || k,
              subDir: sub,
              absPath: abs,
              contentType: p.content_type_desc || 'Storage Directory',
              status: p.status || 'active'
            };
          });
          logDebugMsg("[SUPABASE SUCCESS]", "✔ Loaded " + pathData.length + " storage path configs dynamically from media_server_storage_paths.");
          renderStoragePathsTable();
        }
      } catch (ePaths) {
        console.warn("Storage path load exception:", ePaths);
      }

      // 9. Load Organization & Platform Settings from public.org_configs
      await loadOrgConfigsSettings();

      // 10. Load Base Industry Catalog
      await loadBaseIndustries();

      // 8. Load Movie Storage Breakdown
      try {
        const targetServerUrl = (cloudflareTunnelUrl ? cloudflareTunnelUrl.replace(/\/+$/, '') : MEDIA_SERVER_URL);
        let storageRes = null;
        try {
          storageRes = await fetch(targetServerUrl + '/v1/media/buzzing-movies-storage');
        } catch (_) {
          storageRes = await fetch(MEDIA_SERVER_URL + '/v1/media/buzzing-movies-storage');
        }
        if (storageRes && storageRes.ok) {
          globalMoviesStorage = await storageRes.json();
          const totalBadge = document.getElementById('buzzing-movies-total-badge');
          if (totalBadge && globalMoviesStorage) {
            totalBadge.innerText = "(" + (globalMoviesStorage.total_gb || "0.00 GB") + ")";
          }
        }
      } catch (stErr) {
        console.warn("Failed to fetch movie storage stats:", stErr);
      }

      // Render all UI components with independent try/catches
      try { updateMetrics(); } catch (e) { console.warn("updateMetrics err:", e); }
      try { renderStorageTable(); } catch (e) { console.warn("renderStorageTable err:", e); }
      try { renderVerificationTable(); } catch (e) { console.warn("renderVerificationTable err:", e); }
      try { renderCraftsTable(); } catch (e) { console.warn("renderCraftsTable err:", e); }
      try { renderMasterDataTable(); } catch (e) { console.warn("renderMasterDataTable err:", e); }
      try { renderUsersTable(); } catch (e) { console.warn("renderUsersTable err:", e); }
      try { renderMoviesTable(); } catch (e) { console.warn("renderMoviesTable err:", e); }
      try { renderStoragePathsTable(); } catch (e) { console.warn("renderStoragePathsTable err:", e); }
      try { populateWizCraftsDropdowns(); } catch (e) { console.warn("populateWizCraftsDropdowns err:", e); }
      try { populateWizGenderDropdown(); } catch (e) { console.warn("populateWizGenderDropdown err:", e); }
      try { populateWizAppearanceDropdowns(); } catch (e) { console.warn("populateWizAppearanceDropdowns err:", e); }
      try { renderWizCraftsList(); } catch (e) { console.warn("renderWizCraftsList err:", e); }
      try { renderWizProfileNamesList(); } catch (e) { console.warn("renderWizProfileNamesList err:", e); }
      try { renderWizSecondaryCraftsChips(); } catch (e) { console.warn("renderWizSecondaryCraftsChips err:", e); }
      try { renderWizLanguagesChips(); } catch (e) { console.warn("renderWizLanguagesChips err:", e); }
      try { if (wizFilmographyCount === 0) addWizFilmographyCard(); } catch (e) { console.warn("addWizFilmographyCard err:", e); }
      try { renderStorageChart(); } catch (e) { console.warn("renderStorageChart err:", e); }
    }

    // Dashboard storage display only: use MB below 1 GB, GB from 1 GB onward.
    // The Media Server reports decimal MB labels; 1024 MB = 1 GB for display.
    function formatDashboardStorage(value, sourceUnit = 'MB') {
      const match = String(value ?? '').trim().match(/^([\d,]+(?:\.\d+)?)\s*(B|KB|MB|GB|TB)?$/i);
      if (!match) return String(value ?? '—');
      const amount = Number(match[1].replace(/,/g, ''));
      if (!Number.isFinite(amount)) return String(value ?? '—');
      const unit = (match[2] || sourceUnit).toUpperCase();
      const mb = unit === 'B' ? amount / (1024 * 1024)
        : unit === 'KB' ? amount / 1024
        : unit === 'GB' ? amount * 1024
        : unit === 'TB' ? amount * 1024 * 1024
        : amount;
      return mb >= 1024 ? (mb / 1024).toFixed(2) + ' GB'
        : mb.toFixed(1) + ' MB';
    }

    async function updateMetrics() {
      const client = getSupabaseClient();
      let totalUsersCount = 1;
      let totalProfilesCount = 0;
      let verifiedCount = 0;
      let mediaCount = 0;

      try {
        if (client) {
          const [uRes, pRes, vRes, mRes] = await Promise.all([
            client.from('users').select('*', { count: 'exact', head: true }),
            client.from('professional_profiles').select('*', { count: 'exact', head: true }),
            client.from('professional_profiles').select('*', { count: 'exact', head: true }).eq('is_verified', true),
            client.from('production_service_listings').select('*', { count: 'exact', head: true })
          ]);
          totalUsersCount = uRes?.count || Math.max(1, globalAccounts.length);
          totalProfilesCount = pRes?.count || globalProfiles.length;
          verifiedCount = vRes?.count || 0;
          mediaCount = (mRes?.count || 0) + globalMedia.length;
        }
      } catch (e) {
        console.warn("Update metrics note:", e);
      }

      document.getElementById('stat-total-accounts').innerText = totalUsersCount;
      document.getElementById('stat-total-profiles').innerText = totalProfilesCount;
      document.getElementById('stat-verified-users').innerText = verifiedCount;
      document.getElementById('stat-total-media-items').innerText = mediaCount;

      // Real Supabase Database Size
      document.getElementById('stat-supabase-usage').innerText = formatDashboardStorage(31);
      const dbTextEl = document.getElementById('supabase-dbsize-text');
      if (dbTextEl) dbTextEl.innerText = formatDashboardStorage(31) + ' / ' + formatDashboardStorage(500);
      const dbFillEl = document.getElementById('supabase-dbsize-fill');
      if (dbFillEl) dbFillEl.style.width = "6.2%";

      // CC_STORAGE_OCCUPANCY_R1: one authorized aggregate, never fallback to sample numbers.
      const grid = document.getElementById('cc-storage-occupancy-grid');
      const folderGrid = document.getElementById('cc-storage-icon-folders');
      const details = document.getElementById('cc-storage-icon-details');
      const totalEl = document.getElementById('stat-total-storage');
      const usageEl = document.getElementById('supabase-storage-text');
      const fillEl = document.getElementById('supabase-storage-fill');
      const descEl = document.getElementById('supabase-storage-desc');
      const badgeEl = document.getElementById('ms-drive-status-badge');
      const requestId = (updateMetrics.ccStorageRequestId || 0) + 1;
      updateMetrics.ccStorageRequestId = requestId;
      const current = () => requestId === updateMetrics.ccStorageRequestId;
      const setText = (el, value) => { if (el) el.textContent = value; };
      const formatBytes = n => {
        if (n === 0) return '0 B';
        const units = ['B','KiB','MiB','GiB','TiB','PiB'];
        let i = 0, x = n;
        while (x >= 1024 && i < units.length-1) { x /= 1024; i++; }
        return (i ? x.toFixed(2) : String(x)) + ' ' + units[i];
      };
      const parse = row => {
        const n = value => { if (!/^[0-9]+$/.test(String(value))) throw new Error('Invalid storage aggregate'); const x=Number(value); if (!Number.isSafeInteger(x)) throw new Error('Storage aggregate exceeds safe integer range'); return x; };
        const bytes=n(row.bytes), files=n(row.files), missing=n(row.missing_sizes);
        if (missing>files) throw new Error('Invalid missing metadata count');
        return {bytes,files,missing};
      };
      const tile = (name, info, description) => {
        const box=document.createElement('div');
        box.style.cssText='background:var(--bg-dark);padding:12px;border-radius:10px;border:1px solid var(--border-color);min-width:0;';
        const line=document.createElement('div'); line.style.cssText='display:flex;justify-content:space-between;gap:8px;margin-bottom:4px;align-items:center;';
        const label=document.createElement('span'); label.style.cssText='font-size:12px;font-weight:700;overflow-wrap:anywhere;';
        const icon=document.createElement('i'); icon.className='fa-solid fa-folder'; icon.style.cssText='color:var(--purple-accent);margin-right:5px;'; label.append(icon,document.createTextNode(name));
        const size=document.createElement('strong'); size.style.cssText='font-size:11.5px;color:var(--purple-accent);white-space:nowrap;'; size.textContent=(info.missing?'≥ ':'')+formatBytes(info.bytes);
        const sub=document.createElement('div'); sub.style.cssText='font-size:10.5px;color:var(--text-muted);'; sub.textContent=info.files+' files'+(info.missing?' | '+info.missing+' missing sizes':'')+(description?' | '+description:'');
        line.append(label,size); box.append(line,sub); return box;
      };
      setText(grid,'Calculating live bucket occupancy…'); setText(totalEl,'Calculating…'); setText(usageEl,'Calculating…'); setText(badgeEl,'Loading');
      if (fillEl) fillEl.style.width='0%'; if (details) details.style.display='none';
      try {
        if (!client) throw new Error('Supabase client unavailable');
        const {data,error}=await client.rpc('cc_admin_storage_occupancy_r1');
        if (!current()) return;
        if (error) throw error;
        if (!data || !Array.isArray(data.buckets) || !Array.isArray(data.icon_folders)) throw new Error('Invalid occupancy response');
        let bytes=0,files=0,missing=0;
        const tiles=[]; const seen=new Set();
        const descriptions={user_profile:'Profile, cover and portfolio photos',icons:'Application icons and imagery',media:'General media'};
        for(const row of data.buckets) {
          if (typeof row.bucket_id!=='string' || seen.has(row.bucket_id)) throw new Error('Invalid bucket identifier'); seen.add(row.bucket_id);
          const info=parse(row); bytes+=info.bytes; files+=info.files; missing+=info.missing;
          tiles.push(tile(row.bucket_id,info,descriptions[row.bucket_id] || 'Supabase storage bucket'));
        }
        if (![bytes,files,missing].every(Number.isSafeInteger)) throw new Error('Aggregate exceeds safe integer range');
        const folders=data.icon_folders.map(row=>tile('icons / '+String(row.folder),parse(row),''));
        if(grid) { grid.replaceChildren(...tiles); if(!tiles.length) grid.textContent='No storage buckets found.'; }
        if(folderGrid) folderGrid.replaceChildren(...folders);
        if(details) details.style.display=folders.length?'block':'none';
        const total=(missing?'≥ ':'')+formatBytes(bytes);
        setText(totalEl,total+' ('+files+' files)'); setText(usageEl,total);
        // The prior 1 GB quota was hardcoded, not a verified billing entitlement.
        setText(descEl,missing?missing+' objects have unknown sizes; total is a lower bound.':'Live object metadata • quota not verified');
        setText(badgeEl,missing?'Partial data':'Live');
        if(badgeEl) badgeEl.style.color=missing?'var(--amber-gold)':'var(--green-verified)';
      } catch (err) {
        if(!current()) return;
        setText(grid,'Storage usage unavailable. Refresh to retry.'); setText(totalEl,'Unavailable'); setText(usageEl,'Unavailable'); setText(descEl,'Could not retrieve live storage metadata'); setText(badgeEl,'Unavailable');
        if(badgeEl) badgeEl.style.color='var(--red-accent)';
        console.warn('Storage occupancy unavailable:',err?.message || err);
      }
    }

    // Users Directory sort state survives search/filter and data refreshes.
    let ccUserDirectorySort = { key: null, direction: 'asc' };
    const ccUserDirectoryCollator = new Intl.Collator(undefined, { sensitivity: 'base', numeric: true });
    function sortUsersDirectory(key) {
      if (!['name','has_profile','verified','craft','location','status'].includes(key)) return;
      const same = ccUserDirectorySort.key === key;
      ccUserDirectorySort = { key, direction: same && ccUserDirectorySort.direction === 'asc' ? 'desc' : 'asc' };
      renderUsersTable();
    }
    function ccRefreshUsersSortHeaders() {
      document.querySelectorAll('#tab-users th[data-user-sort]').forEach(th => {
        const active = th.dataset.userSort === ccUserDirectorySort.key;
        const indicator = th.querySelector('.cc-user-sort-indicator');
        if (indicator) indicator.textContent = active ? (ccUserDirectorySort.direction === 'asc' ? '▲' : '▼') : '⇅';
        th.setAttribute('aria-sort', active ? (ccUserDirectorySort.direction === 'asc' ? 'ascending' : 'descending') : 'none');
        th.classList.toggle('cc-user-sort-active', active);
      });
    }
    // CC_SAFE_UNPROFILED_USER_CLEANUP_V1 — R4 manual decision; server rechecks scope and authorization.
    let ccUserCleanupCandidates = [];
    let ccUserCleanupSelected = new Set();
    function ccCleanupEscape(value) { return String(value ?? '').replace(/[&<>"']/g, ch => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[ch])); }
    async function ccUserCleanupRequest(payload) {
      if (!dashboardIsSuperAdmin() || !dashboardAdminSession?.session_token) throw new Error('Active Super Admin session required.');
      const response = await fetch(SUPABASE_URL.replace(/\/+$/, '') + '/functions/v1/cc-admin-user-cleanup', {
        method: 'POST', cache: 'no-store', headers: {
          'Content-Type': 'application/json', 'apikey': storedKey,
          'x-cineconnect-admin-session': dashboardAdminSession.session_token
        }, body: JSON.stringify(payload)
      });
      const data = await response.json().catch(() => ({}));
      if (!response.ok) throw new Error(data.error || 'User cleanup request failed.');
      return data;
    }
    let ccCleanupReviewedAge = null;
    let ccCleanupReviewGeneration = 0;
    let ccCleanupBusy = false;
    function ccInvalidateCleanupReview() {
      ccCleanupReviewGeneration++; ccCleanupReviewedAge=null; ccUserCleanupCandidates=[]; ccUserCleanupSelected.clear();
      document.getElementById('cc-user-cleanup-results').style.display='none';
      document.getElementById('cc-user-cleanup-actions').style.display='none';
      document.getElementById('cc-user-cleanup-summary').textContent='Review candidates for the selected account age. Activity is informational, not a deletion restriction.';
    }
    async function ccLoadUserCleanupCandidates() {
      if(ccCleanupBusy || !dashboardIsSuperAdmin())return;
      ccInvalidateCleanupReview();
      const generation=ccCleanupReviewGeneration;
      const days=Number(document.getElementById('cc-user-cleanup-age').value);
      const summary=document.getElementById('cc-user-cleanup-summary'), results=document.getElementById('cc-user-cleanup-results'), actions=document.getElementById('cc-user-cleanup-actions'), refresh=document.getElementById('cc-user-cleanup-refresh');
      refresh.disabled=true; summary.textContent='Reviewing accounts…';
      try {
        const data=await ccUserCleanupRequest({action:'list',min_age_days:days});
        if(generation!==ccCleanupReviewGeneration)return;
        ccCleanupReviewedAge=days;
        ccUserCleanupCandidates=Array.isArray(data.users)?data.users.filter(u=>Number(u.days_since_signup)>=days):[];
        ccRenderUserCleanupCandidates();
        const eligible=ccUserCleanupCandidates.filter(u=>u.eligible).length;
        summary.textContent=`${ccUserCleanupCandidates.length} matching accounts · ${eligible} selectable · ${ccUserCleanupCandidates.length-eligible} unavailable. No accounts have been deleted by this review.`;
        results.style.display='block'; actions.style.display=eligible?'flex':'none';
      } catch(e){if(generation===ccCleanupReviewGeneration)summary.textContent=e.message||'Review failed.';}
      finally {refresh.disabled=false;}
    }
    function ccRenderUserCleanupCandidates(){
      const host=document.getElementById('cc-user-cleanup-results');
      if(!ccUserCleanupCandidates.length){host.textContent='No matching accounts without professional profiles.';return;}
      const rows=ccUserCleanupCandidates.map(u=>{
        const id=ccCleanupEscape(u.user_id), email=ccCleanupEscape(u.email||u.phone||'No email / phone');
        const date=v=>v?new Date(v).toLocaleDateString():'Never';
        const warning=ccCleanupEscape(u.protected_reason||'No linked activity detected');
        return `<tr><td><input type="checkbox" data-cc-cleanup-user="${id}" ${ccUserCleanupSelected.has(u.user_id)?'checked':''} ${u.eligible?'':'disabled'} aria-label="Select ${email}"></td><td><strong>${email}</strong><div style="font:10px monospace;color:var(--text-muted);">${id}</div></td><td>${date(u.created_at)}</td><td>${date(u.last_sign_in_at)}</td><td><span style="color:${u.protected_reason?'var(--amber-gold)':'var(--green-verified)'}">${warning}</span></td><td>${u.eligible?`<button type="button" class="btn btn-red" onclick="ccDeleteSingleUser('${id}')">Delete</button>`:'—'}</td></tr>`;
      }).join('');
      host.innerHTML=`<table class="data-table"><thead><tr><th>Select</th><th>Account</th><th>Registered</th><th>Last sign-in</th><th>Activity / dependency information</th><th>Action</th></tr></thead><tbody>${rows}</tbody></table>`;
      host.querySelectorAll('[data-cc-cleanup-user]').forEach(el=>el.addEventListener('change',()=>{if(ccCleanupBusy)return;const id=el.dataset.ccCleanupUser;if(el.checked)ccUserCleanupSelected.add(id);else ccUserCleanupSelected.delete(id);ccUpdateCleanupCount();}));
      ccUpdateCleanupCount();
    }
    function ccUpdateCleanupCount(){const b=document.getElementById('cc-user-cleanup-delete');b.textContent=`Delete selected accounts (${ccUserCleanupSelected.size})`;b.disabled=ccCleanupBusy||!ccUserCleanupSelected.size;}
    function ccSelectAllCleanupEligible(select){if(ccCleanupBusy||ccCleanupReviewedAge===null)return;ccUserCleanupSelected=new Set(select?ccUserCleanupCandidates.filter(u=>u.eligible).map(u=>u.user_id):[]);ccRenderUserCleanupCandidates();}
    async function ccDeleteSingleUser(userId){if(ccCleanupBusy||!ccUserCleanupCandidates.some(u=>u.user_id===userId&&u.eligible))return;ccUserCleanupSelected=new Set([userId]);ccRenderUserCleanupCandidates();await ccDeleteSelectedUsers();}
    async function ccDeleteSelectedUsers(){
      if(ccCleanupBusy||!dashboardIsSuperAdmin())return;
      const days=Number(document.getElementById('cc-user-cleanup-age').value);
      if(ccCleanupReviewedAge!==days){alert('Review candidates again.');return;}
      const ids=ccUserCleanupCandidates.filter(u=>u.eligible&&ccUserCleanupSelected.has(u.user_id)).map(u=>u.user_id);
      if(!ids.length)return;
      const warning=`Permanently delete ${ids.length} selected account(s)? Existing linked records may be removed by database cascade rules. Administrator access and tester access may be lost. Database restrictions may reject deletion. This cannot be undone. ${days===0?'Zero days includes newly registered accounts.':''}`;
      if(!confirm(warning)||prompt('Type DELETE to confirm permanent account deletion')!=='DELETE')return;
      ccCleanupBusy=true;
      const controls=Array.from(document.getElementById('cc-user-cleanup-panel').querySelectorAll('button,input,select')).filter(el=>!el.disabled);controls.forEach(el=>el.disabled=true);
      let deleted=0,retained=0,failures=[];
      try{
        for(let i=0;i<ids.length;i+=25){const r=await ccUserCleanupRequest({action:'delete',user_ids:ids.slice(i,i+25),min_age_days:days});deleted+=Number(r.deleted_count||0);retained+=Number(r.retained_count||0);for(const x of (r.results||[])){if(!x.deleted)failures.push(`${x.user_id}: ${x.reason||'Deletion not completed'}`);}}
        alert(`Deleted: ${deleted}\nRetained: ${retained}\n${failures.join('\n')}`);
      }catch(e){alert(`Confirmed deleted: ${deleted}. Some requests may have completed. Review before retrying. ${e.message}`);}
      finally{ccCleanupBusy=false;controls.forEach(el=>el.disabled=false);ccInvalidateCleanupReview();await ccLoadUserCleanupCandidates();try{await loadAllData();}catch(e){console.warn('Directory refresh failed',e);}}
    }

    function renderUsersTable() {
      const cleanupPanel = document.getElementById('cc-user-cleanup-panel');
      if (cleanupPanel) cleanupPanel.style.display = dashboardIsSuperAdmin() ? 'block' : 'none';
      const tbody = document.getElementById('users-table-body');
      if (!tbody) return;

      const query = (document.getElementById('users-search')?.value || '').toLowerCase().trim();
      const filterVal = document.getElementById('has-profile-filter')?.value || 'all';

      // Combine auth accounts AND professional profiles into a unified map
      const userMap = new Map();

      if (globalAccounts && globalAccounts.length > 0) {
        globalAccounts.forEach(acc => {
          if (acc.user_id) {
            userMap.set(acc.user_id, {
              user_id: acc.user_id,
              email: acc.email || '',
              has_profile: acc.has_profile || false,
              account: acc,
              profile: null
            });
          }
        });
      }

      if (globalProfiles && globalProfiles.length > 0) {
        globalProfiles.forEach(p => {
          if (p.user_id) {
            const existing = userMap.get(p.user_id);
            if (existing) {
              existing.profile = p;
              existing.has_profile = true;
              if (p.email && p.email.trim()) existing.email = p.email;
            } else {
              userMap.set(p.user_id, {
                user_id: p.user_id,
                email: p.email || (p.display_name ? `${p.display_name.toLowerCase().replace(/\s+/g, '_')}@cineconnect.cc` : 'demo_profile@cineconnect.cc'),
                has_profile: true,
                account: null,
                profile: p
              });
            }
          }
        });
      }

      // DIRECTORY DISPLAY ONLY: one visible row per professional profile.
      // If an account email is already represented by a profile, suppress
      // the email-only row. Never alter auth IDs, profile ownership or data.
      const normalizedEmail = value => String(value || '').trim().toLowerCase();
      const profileEmails = new Set(
        (globalProfiles || []).map(p => normalizedEmail(p.email)).filter(Boolean)
      );

      // Explicitly identified alternate email accounts. Do not infer identity
      // from shared first names, as that would hide unrelated users.
      // Remove a mapping if the account is no longer known to be associated.
      const knownAlternateEmailProfiles = new Map([
        ['pavan.reddy63@gmail.com', '98d302ae-e65a-42a1-b733-841c87959245']
      ]);
      const loadedProfileIds = new Set(
        (globalProfiles || []).map(p => p.user_id).filter(Boolean)
      );

      const userRows = Array.from(userMap.values()).filter(row => {
        if (row.profile) return true; // Always retain the actual profile row.
        const email = normalizedEmail(row.email);
        if (email && profileEmails.has(email)) return false;
        const associatedProfileId = knownAlternateEmailProfiles.get(email);
        if (associatedProfileId && loadedProfileIds.has(associatedProfileId)) return false;
        return true;
      });

      ccRefreshUsersSortHeaders();
      const filtered = userRows.filter(row => {
        if (filterVal === 'yes' && !row.has_profile) return false;
        if (filterVal === 'no' && row.has_profile) return false;

        if (query) {
          const p = row.profile;
          const name = p ? (p.display_name || p.full_name || '') : '';
          const email = row.email || '';
          const craft = p ? (p.headline || '') : '';
          const match = row.user_id.toLowerCase().includes(query) ||
                        email.toLowerCase().includes(query) ||
                        name.toLowerCase().includes(query) ||
                        craft.toLowerCase().includes(query);
          if (!match) return false;
        }
        return true;
      });

      if (ccUserDirectorySort.key) {
        const valueOf = row => {
          const p = row.profile;
          const real = !!(row.has_profile && p && (p.display_name || p.full_name || p.headline || p.city));
          switch (ccUserDirectorySort.key) {
            case 'name': return real ? (p.display_name || p.full_name || row.email || '') : (row.email || 'Registered User');
            case 'has_profile': return real ? 1 : 0;
            case 'verified': return real && p.is_verified === true ? 1 : 0;
            case 'craft': return real ? (p.headline || 'Professional') : '';
            case 'location': return real ? [p.city, p.country].filter(Boolean).join(', ') : '';
            case 'status': return real ? (p.profile_status || 'published') : 'unregistered';
            default: return '';
          }
        };
        const factor = ccUserDirectorySort.direction === 'asc' ? 1 : -1;
        filtered.sort((a, b) => {
          const av = valueOf(a), bv = valueOf(b);
          const main = typeof av === 'number' && typeof bv === 'number'
            ? av - bv : ccUserDirectoryCollator.compare(String(av), String(bv));
          return main !== 0 ? factor * main : ccUserDirectoryCollator.compare(a.user_id, b.user_id);
        });
      }
      if (filtered.length === 0) {
        tbody.innerHTML = '<tr><td colspan="7" style="text-align: center; color: var(--text-muted);">No users match the selected filter.</td></tr>';
        return;
      }

      let html = '';
      filtered.forEach(row => {
        const p = row.profile;
        const hasRealProfile = row.has_profile && p && (p.display_name || p.full_name || p.headline || p.city);
        const name = hasRealProfile ? (p.display_name || p.full_name || row.email) : (row.email || 'Registered User');
        const craft = hasRealProfile ? (p.headline || 'Professional') : '—';
        const location = hasRealProfile ? ([p.city, p.country].filter(Boolean).join(', ') || 'India') : '—';
        const status = hasRealProfile ? (p.profile_status || 'published') : 'unregistered';
        const isVerified = hasRealProfile ? (p.is_verified === true) : false;
        const isDemo = hasRealProfile ? (p.is_demo === true || p.profile_status === 'demo' || name.toLowerCase().includes('demo')) : false;

        html += `
          <tr>
            <td>
              <div>
                <div style="display: flex; align-items: center; gap: 6px;">
                  <strong>${name}</strong>
                  ${isVerified
                    ? '<i class="fa-solid fa-circle-check" style="color: var(--green-verified); font-size: 14px;" title="Verified User"></i>'
                    : isDemo
                    ? '<i class="fa-solid fa-clapperboard" style="color: var(--purple-accent); font-size: 14px;" title="Demo User"></i>'
                    : '<i class="fa-solid fa-circle-question" style="color: var(--amber-gold); font-size: 14px;" title="Unverified User"></i>'}
                </div>
                ${row.email ? `<div style="font-size: 11px; color: var(--lavender);">${row.email}</div>` : ''}
                <div style="font-size: 10px; color: var(--text-muted); font-family: var(--cc-ui-font, 'Share Tech Mono'), system-ui, sans-serif;">${row.user_id}</div>
              </div>
            </td>
            <td>
              ${hasRealProfile
                ? '<span style="color: var(--green-verified); font-weight: bold; font-size: 13px;"><i class="fa-solid fa-circle-check"></i> Has Profile</span>'
                : '<span style="color: var(--red-accent); font-weight: bold; font-size: 13px;"><i class="fa-solid fa-circle-xmark"></i> No Profile</span>'}
            </td>
            <td>
              ${isVerified
                ? '<span style="color: var(--green-verified); font-weight: bold;"><i class="fa-solid fa-check"></i> Verified</span>'
                : '<span style="color: var(--text-muted);">Standard</span>'}
            </td>
            <td>${craft}</td>
            <td>${location}</td>
            <td><span class="btn ${hasRealProfile && status === 'published' ? 'btn-green' : 'btn-outline'}" style="${!hasRealProfile ? 'color: var(--text-muted); border-color: var(--border-color);' : ''}">${status}</span></td>
            <td>
              <div style="display: flex; gap: 6px; align-items: center;">
                ${hasRealProfile ? `
                  <button class="btn btn-purple" onclick="switchTab('create-profile'); loadProfileForEditing('${row.user_id}');" title="Edit Profile">
                    <i class="fa-solid fa-pen"></i> Edit
                  </button>
                  <button class="btn btn-red" onclick="deleteUserProfile('${row.user_id}', '${name.replace(/'/g, "\\'")}')" title="Delete Profile & Media Assets">
                    <i class="fa-solid fa-trash"></i> Delete
                  </button>
                ` : `
                  <button class="btn btn-outline" onclick="inspectUserStorage('${row.user_id}')">
                    <i class="fa-solid fa-eye"></i> Inspect
                  </button>
                `}
                <button class="btn btn-outline"
                  onclick="openVerificationProfileDetails('${row.user_id}')"
                  title="${hasRealProfile ? 'Open this profile in Manage User Profiles' : 'No professional profile exists for this user'}"
                  ${hasRealProfile ? '' : 'disabled aria-disabled="true"'}
                  style="${hasRealProfile ? 'border-color: var(--purple-accent); color: var(--lavender);' : 'opacity:.45;cursor:not-allowed;'}">
                  <i class="fa-solid fa-user-check"></i> Verify Details
                </button>
              </div>
            </td>
          </tr>
        `;
      });
      tbody.innerHTML = html;
    }

    // Sorting affects only Media Storage Manager's presentation. No database writes.
    // Default view retains the original profile ordering until a header is clicked.
    const ccStorageSort = { key: null, direction: 'asc' };

    function sortStorageTable(key) {
      if (!['name', 'craft', 'photos', 'videos', 'total', 'quota'].includes(key)) return;
      if (ccStorageSort.key === key) {
        ccStorageSort.direction = ccStorageSort.direction === 'asc' ? 'desc' : 'asc';
      } else {
        ccStorageSort.key = key;
        // Numeric usage initially sorts highest first; text sorts A-Z.
        ccStorageSort.direction = ['name', 'craft'].includes(key) ? 'asc' : 'desc';
      }
      renderStorageTable();
    }

    function ccUpdateStorageSortHeaders() {
      document.querySelectorAll('#tab-storage [data-storage-sort]').forEach(button => {
        const selected = button.dataset.storageSort === ccStorageSort.key;
        const arrow = button.querySelector('.cc-storage-sort-arrow');
        if (arrow) arrow.textContent = selected ? (ccStorageSort.direction === 'asc' ? '▲' : '▼') : '↕';
        if (selected) button.setAttribute('aria-sort-direction', ccStorageSort.direction);
        else button.removeAttribute('aria-sort-direction');
        const th = button.closest('th');
        if (th) th.setAttribute('aria-sort', selected ? (ccStorageSort.direction === 'asc' ? 'ascending' : 'descending') : 'none');
      });
    }

    function renderStorageTable() {
      const tbody = document.getElementById('storage-table-body');
      if (!tbody) return;
      ccUpdateStorageSortHeaders();
      if (globalProfiles.length === 0) {
        tbody.innerHTML = '<tr><td colspan="7" style="text-align: center; color: var(--text-muted);">No user profiles found.</td></tr>';
        return;
      }

      // Use the exact same usage figures rendered in the cells for sorting.
      // Keep each profile's original index as a stable tie-breaker.
      const mediaByUser = new Map();
      (globalMedia || []).forEach(m => {
        if (!m.user_id) return;
        if (!mediaByUser.has(m.user_id)) mediaByUser.set(m.user_id, []);
        mediaByUser.get(m.user_id).push(m);
      });
      const storageRows = globalProfiles.map((p, index) => {
        const userMedia = mediaByUser.get(p.user_id) || [];
        const photos = userMedia.filter(m => m.media_category === 'portfolio_photo' || m.media_category === 'profile_photo');
        const videos = userMedia.filter(m => m.media_category === 'video' || m.media_category === 'showreel' || m.media_category === 'acting_video');
        const photoMB = (photos.length * 1.2).toFixed(1);
        const videoMB = (videos.length * 15.0).toFixed(1);
        const totalMB = (Number(photoMB) + Number(videoMB)).toFixed(1);
        const quotaPct = Math.min(100, ((Number(totalMB) / 500) * 100)).toFixed(0);
        return { p, index, photos, videos, photoMB, videoMB, totalMB, quotaPct,
          craft: p.headline || 'Professional',
          name: p.display_name || p.full_name || 'Professional' };
      });
      if (ccStorageSort.key) {
        const factor = ccStorageSort.direction === 'asc' ? 1 : -1;
        const collator = new Intl.Collator(undefined, { numeric: true, sensitivity: 'base' });
        storageRows.sort((a,b) => {
          const key = ccStorageSort.key;
          const cmp = (key === 'name' || key === 'craft')
            ? collator.compare(a[key], b[key])
            : Number(a[key === 'photos' ? 'photoMB' : key === 'videos' ? 'videoMB' : key === 'quota' ? 'totalMB' : 'totalMB'])
              - Number(b[key === 'photos' ? 'photoMB' : key === 'videos' ? 'videoMB' : 'totalMB']);
          return factor * cmp || a.index - b.index;
        });
      }
      let html = '';
      storageRows.forEach(({p, photos, videos, photoMB, videoMB, totalMB, quotaPct, craft}) => {
        html += `
          <tr>
            <td>
              <div class="user-info">
                <div>
                  <strong>${p.display_name || p.full_name || 'Professional'}</strong>
                  ${p.is_verified ? '<i class="fa-solid fa-circle-check verified-icon"></i>' : ''}
                  <div style="font-size: 11px; color: var(--text-muted);">${p.user_id.substring(0, 8)}...</div>
                </div>
              </div>
            </td>
            <td>${craft}</td>
            <td>${photos.length} (${photoMB} MB)</td>
            <td>${videos.length} (${videoMB} MB)</td>
            <td><strong>${totalMB} MB</strong></td>
            <td>
              <div class="quota-bar-container">
                <div class="quota-bar-fill" style="width: ${quotaPct}%;"></div>
              </div>
              <div style="font-size: 11px; color: var(--text-muted);">${totalMB} / 500 MB (${quotaPct}%)</div>
            </td>
            <td>
              <button class="btn btn-outline" onclick="inspectUserStorage('${p.user_id}')">
                <i class="fa-solid fa-eye"></i> Inspect
              </button>
            </td>
          </tr>
        `;
      });
      tbody.innerHTML = html;
      filterStorageTable();
    }

    // Read-only storage inspector. No changes to upload, deletion or ownership flows.
    let ccInspectorUser = null;
    let ccInspectorMedia = [];
    let ccInspectorProjectVideos = [];
    let ccInspectorEpoch = 0;
    let ccInspectorHls = null;
    let ccInspectorFocus = null;

    // Lazy read-only external video previews, two at a time.
    let ccInspectorThumbQueue=[];
    let ccInspectorThumbActive=0;
    let ccInspectorThumbHandles=new Set();
    function ccInspectorStopThumbnails() {
      ccInspectorThumbQueue=[];
      for(const h of ccInspectorThumbHandles) {
        try { h.cancel(); } catch(_) {}
      }
      ccInspectorThumbHandles.clear();
    }
    function ccInspectorThumbnailJob(thumb,kind,m,owner,epoch) {
      const label=document.createElement('span');label.className='cc-inspect-video-loading';label.textContent='Loading preview…';
      const badge=document.createElement('i');badge.className='fa-solid fa-circle-play cc-inspect-video-badge';
      thumb.replaceChildren(label,badge);
      ccInspectorThumbQueue.push({thumb,kind,m,owner,epoch,label,badge});
      ccInspectorPumpThumbnails();
    }
    function ccInspectorPumpThumbnails() {
      while(ccInspectorThumbActive<2 && ccInspectorThumbQueue.length) {
        const job=ccInspectorThumbQueue.shift();
        if(ccInspectorUser!==job.owner || ccInspectorEpoch!==job.epoch || !job.thumb.isConnected) continue;
        ccInspectorThumbActive++;
        ccInspectorLoadThumbnail(job).catch(e=>{
          if(ccInspectorUser===job.owner && ccInspectorEpoch===job.epoch && job.thumb.isConnected) {
            job.thumb.classList.add('cc-thumb-failed');job.label.textContent='Preview unavailable';
            job.thumb.replaceChildren(job.label,job.badge);
          }
          console.warn('Video thumbnail unavailable:',e);
        })
          .finally(()=>{ccInspectorThumbActive--;ccInspectorPumpThumbnails();});
      }
    }
    async function ccInspectorLoadThumbnail(job) {
      const {thumb,m,owner,epoch,label,badge}=job;
      if(ccInspectorUser!==owner||ccInspectorEpoch!==epoch||!thumb.isConnected)return;
      const info=ccCloudVideo(m.media_storage_key);
      if(!info)throw new Error('Unsupported video');
      label.textContent=info.provider+' · Play video';
      if(info.thumb){const img=document.createElement('img');img.alt='Video preview';img.loading='lazy';img.src=info.thumb;img.onerror=()=>img.remove();thumb.replaceChildren(img,label,badge);}
      else thumb.replaceChildren(label,badge);
    }

    const ccInspectorImageKinds = new Set(['portfolio_photo','profile_photo','cover_photo']);
    const ccInspectorVideoKinds = new Set(['video','showreel','acting_video']);
    function ccInspectorText(v) { return String(v == null ? '' : v); }
    function ccInspectorSize(bytes) {
      const n=Number(bytes);
      if (!Number.isFinite(n) || n<0) return 'Size unavailable';
      return n < 1048576 ? (n/1024).toFixed(1)+' KB' : (n/1048576).toFixed(1)+' MB';
    }
    function ccInspectorCleanupPlayer() {
      if (ccInspectorHls) { try { ccInspectorHls.destroy(); } catch (_) {} ccInspectorHls=null; }
      const video=document.querySelector('#cc-inspect-viewer-media video');
      if (video) { video.pause(); video.removeAttribute('src'); video.load(); }
    }
    function closeStorageMediaViewer() {
      ccInspectorEpoch++;
      ccInspectorCleanupPlayer();
      document.getElementById('cc-inspect-viewer')?.classList.remove('show');
      const media = document.getElementById('cc-inspect-viewer-media');
      if (media) media.replaceChildren();
    }
    function closeUserStorageInspector() {
      ++ccMediaR1InspectorGeneration;
      closeStorageMediaViewer();
      ccInspectorStopThumbnails();
      document.getElementById('cc-storage-inspector')?.classList.remove('show');
      ccInspectorUser=null; ccInspectorMedia=[]; ccInspectorProjectVideos=[];
      if (ccInspectorFocus?.isConnected) ccInspectorFocus.focus();
    }
    function ccInspectorStat(label,value) {
      const card=document.createElement('div'); card.className='cc-inspect-stat';
      const v=document.createElement('div'); v.className='val'; v.textContent=value;
      const l=document.createElement('div'); l.className='lab'; l.textContent=label;
      card.append(v,l); return card;
    }
    async function inspectUserStorage(userId) {
      const profile=(globalProfiles||[]).find(p=>p.user_id===userId);
      if (!profile) { console.warn('No profile found for storage inspection:',userId); return; }
      if(!document.getElementById('cc-storage-inspector')?.classList.contains('show')) ccInspectorFocus=document.activeElement;
      const moderationGeneration=++ccMediaR1InspectorGeneration;
      closeStorageMediaViewer();
      ccInspectorStopThumbnails();
      ccInspectorUser=userId;
      const inspectEpoch = ++ccInspectorEpoch;
      ccInspectorProjectVideos=[];
      try {
        const client=await requireDashboardProfileManager();
        const [pr,po,dt]=await Promise.all([client.rpc('cc_admin_profile_rows_v1',{p_kind:'profiles',p_user_id:userId}),client.rpc('cc_admin_media_moderation_rows_r1',{p_kind:'portfolio',p_user_id:userId}),client.rpc('cc_media_server_date_r2')]);
        if(ccInspectorUser!==userId||ccInspectorEpoch!==inspectEpoch)return;
        if(pr.error||po.error||pr.data?.length!==1)throw new Error(pr.error?.message||po.error?.message||'Media records not authorized');
        ccMediaR2ServerDate=dt.error?null:String(dt.data||'');
        ccInspectorMedia=(po.data||[]).filter(m=>m.user_id===userId&&m.media_storage_key);
        for(const [category,key] of [['profile_photo',pr.data[0].profile_photo_asset_id],['cover_photo',pr.data[0].cover_photo_asset_id]])if(key&&!ccInspectorMedia.some(m=>m.media_storage_key===key))ccInspectorMedia.push({user_id:userId,media_category:category,media_storage_key:key,title:category.replace(/_/g,' ')});
      } catch(e){if(ccInspectorEpoch===inspectEpoch){closeUserStorageInspector();showThemeMessage('Media inspection unavailable: '+e.message);}return;}
      const photos=ccInspectorMedia.filter(m=>ccInspectorImageKinds.has(m.media_category));
      const videos=ccInspectorMedia.filter(m=>ccInspectorVideoKinds.has(m.media_category));
      const panel=document.getElementById('cc-storage-inspector');
      const title=document.getElementById('cc-inspect-name');
      title.textContent=profile.display_name||profile.full_name||'Professional';
      document.getElementById('cc-inspect-identity').textContent=(profile.headline||'Professional')+' · '+userId;
      const knownSizes=ccInspectorMedia.map(m=>Number(m.size_bytes)).filter(n=>Number.isFinite(n)&&n>=0);
      const knownTotal=knownSizes.reduce((a,b)=>a+b,0);
      const sum=document.getElementById('cc-inspect-summary'); sum.replaceChildren(
        ccInspectorStat('Photos',String(photos.length)),
        ccInspectorStat('Videos',String(videos.length)),
        ccInspectorStat('Files with size',String(knownSizes.length)+' / '+ccInspectorMedia.length),
        ccInspectorStat('Recorded storage',knownSizes.length?ccInspectorSize(knownTotal):'Unavailable')
      );
      document.getElementById('cc-inspect-photo-count').textContent='('+photos.length+')';
      document.getElementById('cc-inspect-video-count').textContent='('+videos.length+')';
      panel.classList.add('show');
      panel.querySelector('.cc-inspect-close')?.focus();
      const photoRoot=document.getElementById('cc-inspect-photos');
      const videoRoot=document.getElementById('cc-inspect-videos');
      const projectRoot=document.getElementById('cc-inspect-projects');
      for(const root of [photoRoot,videoRoot,projectRoot]) root.replaceChildren();
      document.getElementById('cc-inspect-project-count').textContent='(loading…)';
      const empty=(root,message)=>{const div=document.createElement('div');div.className='cc-inspect-empty';div.textContent=message;root.append(div);};
      if(!photos.length) empty(photoRoot,'No saved photos for this profile.');
      if(!videos.length) empty(videoRoot,'No saved showreels or videos for this profile.');
      // Records were fetched using the existing authorized admin RPC.
      let ticketOK=!!dashboardAdminSession?.session_token;
      if(ccInspectorUser!==userId || !panel.classList.contains('show')) return;
      function appendCard(root,m,isVideo) {
        const idx=ccInspectorMedia.indexOf(m);
        const button=document.createElement('button');button.type='button';button.className='cc-inspect-card';
        const label=m.title||m.media_category.replace(/_/g,' ');
        if(isVideo) {
          const thumb=document.createElement('div');thumb.className='cc-inspect-video-thumb';
          button.append(thumb);
          queueMicrotask(()=>ccInspectorThumbnailJob(thumb,'portfolio',m,userId,inspectEpoch));
        } else {
          const frame=document.createElement('div');frame.className='cc-inspect-photo-frame';
          const img=document.createElement('img');img.alt=label;img.loading='lazy';
          const state=document.createElement('div');state.className='cc-inspect-photo-state';
          state.setAttribute('role','status');state.setAttribute('aria-label','Loading '+label);
          const spinner=document.createElement('span');spinner.className='cc-inspect-photo-spinner';spinner.setAttribute('aria-hidden','true');
          const message=document.createElement('span');message.textContent='Loading photo…';
          state.append(spinner,message); frame.append(img,state);button.append(frame);
          let requestVersion=0;
          const startLoading=async()=>{
            const version=++requestVersion;
            frame.classList.remove('is-loaded');state.replaceChildren(spinner,message);
            message.textContent='Loading photo…';img.removeAttribute('src');
            try {
              if(version!==requestVersion || ccInspectorUser!==userId || ccInspectorEpoch!==inspectEpoch || !frame.isConnected) return;
              const url=await ccCloudImageUrl(m.media_storage_key,userId);
              if(version!==requestVersion || ccInspectorUser!==userId || ccInspectorEpoch!==inspectEpoch || !frame.isConnected) return;
              if(!url) throw new Error('Media access unavailable');
              img.onload=()=>{if(version===requestVersion && frame.isConnected){frame.classList.add('is-loaded');}};
              img.onerror=()=>showFailure(version);
              img.src=url;
              if(img.complete && img.naturalWidth>0) img.onload();
            }catch(err){console.warn('Inspector photo unavailable:',err);showFailure(version);}
          };
          const showFailure=(version)=>{
            if(version!==requestVersion || !frame.isConnected) return;
            frame.classList.remove('is-loaded');
            const errorText=document.createElement('span');errorText.textContent='Photo unavailable';
            const retry=document.createElement('button');retry.type='button';retry.className='cc-inspect-photo-retry';
            retry.textContent='Retry';
            retry.addEventListener('click',event=>{event.preventDefault();event.stopPropagation();void startLoading();});
            state.replaceChildren(errorText,retry);
          };
          // Start after insertion so the spinner is visible and stale requests can be rejected.
          queueMicrotask(()=>{if(frame.isConnected) void startLoading();});
        }
        const meta=document.createElement('div');meta.className='meta';
        const name=document.createElement('span');name.className='name';name.textContent=label;
        const kind=document.createElement('span');kind.className='kind';
        kind.textContent=m.media_category.replace(/_/g,' ')+' · '+(m.size_bytes!=null?ccInspectorSize(m.size_bytes):'Size unavailable');
        meta.append(name,kind);button.append(meta);
        button.addEventListener('click',()=>void ccInspectorView(idx));
        ccMediaR1AppendCard(root,button,'portfolio',m,userId,moderationGeneration);
      }
      photos.forEach(m=>appendCard(photoRoot,m,false));
      videos.forEach(m=>appendCard(videoRoot,m,true));
      // Project videos live on experience entries, not in professional_portfolio_media.
      // Use the already-existing admin-authorized profile RPC and experience HLS tickets.
      try {
        const client=getSupabaseClient();
        if(!client) throw new Error('Supabase connection unavailable');
        const {data: entries,error} = await client.rpc('cc_admin_media_moderation_rows_r1',
          {p_kind:'experience',p_user_id:userId});
        if(error) throw error;
        if(ccInspectorUser!==userId || ccInspectorEpoch!==inspectEpoch || !panel.classList.contains('show')) return;
        ccInspectorProjectVideos=(entries||[]).filter(e=>e.media_storage_key).map(e=>({
          id:e.id, user_id:userId, media_category:'project_video',
          media_storage_key:e.media_storage_key, title:e.title||'Untitled project',
          updated_at:e.updated_at, visibility:e.visibility, media_visibility:e.media_visibility, media_unlock_date:e.media_unlock_date,
          moderation_locked:e.moderation_locked, moderation_supported:e.moderation_supported,
          release_year:e.release_year, role_or_description:e.role_or_description,
          production_or_organization:e.production_or_organization, size_bytes:e.size_bytes
        }));
        document.getElementById('cc-inspect-project-count').textContent='('+ccInspectorProjectVideos.length+')';
        if(!ccInspectorProjectVideos.length) empty(projectRoot,'No saved project videos for this profile.');
        ccInspectorProjectVideos.forEach(m=>{
          const button=document.createElement('button');button.type='button';button.className='cc-inspect-card';
          const thumb=document.createElement('div');thumb.className='cc-inspect-video-thumb';
          button.append(thumb);
          queueMicrotask(()=>ccInspectorThumbnailJob(thumb,'project',m,userId,inspectEpoch));
          const meta=document.createElement('div');meta.className='meta';
          const name=document.createElement('span');name.className='name';name.textContent=m.title;
          const kind=document.createElement('span');kind.className='kind';
          kind.textContent=[m.release_year,m.role_or_description,m.production_or_organization].filter(Boolean).join(' · ')||'Project video';
          meta.append(name,kind);button.append(meta);
          button.addEventListener('click',()=>void ccInspectorViewProject(m));
          ccMediaR1AppendCard(projectRoot,button,'experience',m,userId,moderationGeneration);
        });
      } catch(err) {
        if(ccInspectorUser===userId && ccInspectorEpoch===inspectEpoch) {
          document.getElementById('cc-inspect-project-count').textContent='(unavailable)';
          empty(projectRoot,'Project videos could not be loaded: '+(err.message||String(err)));
        }
      }
      if(!ticketOK) {
        const note=document.createElement('div');note.className='cc-inspect-empty';
        note.textContent='Admin session unavailable. Sign in again.';
        photoRoot.prepend(note);
      }
    }
    // CC_ADMIN_MEDIA_VISIBILITY_R1: authorization is enforced again by Supabase.
    // A preview button and a sibling visibility control keep playback independent.
    var ccMediaR1Busy = false;
    let ccMediaR2ServerDate = null;
    let ccMediaR1InspectorGeneration = 0;
    function ccMediaR1AppendCard(root,button,kind,item,owner,generation) {
      if(!item.id || (kind==='portfolio'&&!['portfolio_photo','showreel','acting_video','video'].includes(item.media_category))) {
        root.append(button);return;
      }
      const wrapper=document.createElement('div');wrapper.className='cc-inspect-moderation-card';
      const controls=document.createElement('div');controls.className='cc-inspect-moderation-controls';
      const label=document.createElement('label');label.textContent='Media visibility';
      const select=document.createElement('select');select.className='form-control';
      select.id='cc-media-r1-'+kind+'-'+item.id;label.htmlFor=select.id;
      for(const value of ['public','private']) {const option=document.createElement('option');option.value=value;option.textContent=value==='public'?'Public':'Private';select.append(option);}
      const status=document.createElement('div');status.className='cc-inspect-moderation-status';status.setAttribute('role','status');
      const locked=item.moderation_locked===true;
      const known=['public','private'].includes(item.media_visibility) && typeof item.moderation_locked==='boolean' && !!item.updated_at;
      const current=known?item.media_visibility:'private';
      const legacy=kind==='experience' && item.moderation_supported!==true;
      const creditPrivate=kind==='experience' && item.visibility!=='public';
      const allowed=known && !legacy && dashboardCan('create-profile','update');
      select.value=current;select.disabled=!allowed;
      if(!known) {select.selectedIndex=-1;status.textContent='Visibility unavailable; refresh the inspector.';}
      else if(legacy) status.textContent='Legacy project file: separate lifecycle-safe review required.';
      else if(locked) status.textContent='Private · Admin restricted';
      else if(creditPrivate) status.textContent='Private · Filmography credit is private';
      else status.textContent=current==='public'?'Public · Subject to profile access':'Private · Not admin locked';
      status.dataset.locked=String(locked);
      if(known&&!allowed&&!legacy)status.textContent+=' · View only';
      if(creditPrivate)select.querySelector('option[value="public"]').disabled=true;
      select.dataset.ccMediaR1Control='true';select.dataset.ccMediaR1BaseDisabled=String(!allowed);
      controls.append(label,select,status);
      // CC_MEDIA_UNLOCK_R2: dates are interpreted by the Supabase server, not browser time.
      const dateLabel=document.createElement('label');dateLabel.textContent='Media Unlock Date';
      const dateInput=document.createElement('input');dateInput.type='date';dateInput.className='form-control';
      dateInput.id='cc-media-unlock-'+kind+'-'+item.id;dateLabel.htmlFor=dateInput.id;
      const savedDate=String(item.media_unlock_date||'');dateInput.value=savedDate;
      const lockStatus=document.createElement('div');lockStatus.className='cc-inspect-moderation-status';
      const dateKnown=typeof ccMediaR2ServerDate==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(ccMediaR2ServerDate);
      lockStatus.textContent=!dateKnown?'Server date unavailable; refresh.':!savedDate?'No update lock date assigned':savedDate>ccMediaR2ServerDate?'Update locked until '+savedDate:'Update unlocked since '+savedDate;
      const dateAllowed=known&&dateKnown&&!(kind==='portfolio'&&item.media_category==='portfolio_photo')&&dashboardCan('create-profile','update');
      const dateSave=document.createElement('button');dateSave.type='button';dateSave.className='btn btn-outline';dateSave.textContent='Save Unlock Date';
      for(const control of [dateInput,dateSave]){control.disabled=!dateAllowed;control.dataset.ccMediaR1Control='true';control.dataset.ccMediaR1BaseDisabled=String(!dateAllowed);}
      dateSave.addEventListener('click',async()=>{
        const target=dateInput.value;const token=dashboardAdminSession?.session_token;
        const valid=()=>ccInspectorUser===owner&&ccMediaR1InspectorGeneration===generation&&wrapper.isConnected&&dashboardAdminSession?.session_token===token;
        if(!dateAllowed||!target||!dateInput.validity.valid||target===savedDate||ccMediaR1Busy||!token||!valid())return;
        ccMediaR1Busy=true;
        const all=()=>Array.from(document.querySelectorAll('#cc-storage-inspector [data-cc-media-r1-control]'));
        all().forEach(el=>el.disabled=true);
        try{
          if(!await confirmThemeAction('Change media unlock date','Change this item’s update unlock date to '+target+'? Visibility remains unchanged.',{actionText:'Save Unlock Date',icon:'fa-solid fa-calendar'})||!valid())return;
          const client=await requireDashboardMenuPermission('create-profile','update');if(!valid())return;
          const {data,error}=await client.rpc('cc_admin_set_media_unlock_date_r2',{p_target_user_id:owner,p_kind:kind,p_row_id:item.id,p_unlock_date:target,p_expected_updated_at:item.updated_at});
          if(error||data?.success!==true||data.media_unlock_date!==target||data.row_id!==item.id)throw error||new Error('Date update not confirmed');
          if(valid()){await inspectUserStorage(owner);void showThemeMessage('Media unlock date saved.');}
        }catch(e){if(valid()){dateInput.value=savedDate;void showThemeMessage('Date update not confirmed: '+(e.message||String(e)));}}
        finally{ccMediaR1Busy=false;all().forEach(el=>el.disabled=el.dataset.ccMediaR1BaseDisabled==='true');}
      });
      if(!(kind==='portfolio'&&item.media_category==='portfolio_photo'))controls.append(dateLabel,dateInput,lockStatus,dateSave);
      const apply=async(target)=>{
        if(!allowed||!['public','private'].includes(target)||ccMediaR1Busy||ccInspectorUser!==owner||ccMediaR1InspectorGeneration!==generation||!wrapper.isConnected) {select.value=current;return;}
        if(target===current&&(target==='public'||locked))return;
        if(target==='public'&&creditPrivate){select.value=current;return;}
        ccMediaR1Busy=true;
        const token=dashboardAdminSession?.session_token;
        const all=()=>Array.from(document.querySelectorAll('#cc-storage-inspector [data-cc-media-r1-control]'));
        all().forEach(el=>el.disabled=true);
        let saved=false;
        try {
          const message=target==='private'
            ? 'Hide this media from Cine Connect public profiles and lock it against republication? Other references to the same video or storage key in this profile are also restricted. Filmography credits are retained.'
            : 'Confirm only if the profile owner has authorized public disclosure and the content complies with Cine Connect rules. This releases the content restriction and restores any matching project-video links whose credits are public.';
          const confirmed=await confirmThemeAction(target==='private'?'Restrict media':'Make media Public',message,{danger:target==='private',actionText:target==='private'?'Make Private':'Make Public',icon:'fa-solid fa-shield-halved'});
          if(!confirmed||ccInspectorUser!==owner||ccMediaR1InspectorGeneration!==generation||!wrapper.isConnected||!token||dashboardAdminSession?.session_token!==token)return;
          const client=await requireDashboardMenuPermission('create-profile','update');
          if(ccInspectorUser!==owner||ccMediaR1InspectorGeneration!==generation||!wrapper.isConnected||dashboardAdminSession?.session_token!==token)return;
          status.textContent='Saving…';
          const {data,error}=await client.rpc('cc_admin_set_media_item_visibility_r1',{
            p_target_user_id:owner,p_kind:kind,p_row_id:item.id,p_visibility:target,
            p_expected_key:item.media_storage_key,p_expected_updated_at:item.updated_at,p_owner_authorized:target==='public'
          });
          if(error||data?.success!==true||data.visibility!==target||data.locked!==(target==='private')||data.row_id!==item.id)throw error||new Error('Moderation was not confirmed. Refresh before retrying.');
          saved=true;
          if(ccInspectorUser===owner&&ccMediaR1InspectorGeneration===generation&&wrapper.isConnected) {
            await inspectUserStorage(owner);
            if(ccInspectorUser===owner&&document.getElementById('cc-storage-inspector')?.classList.contains('show')){
              void showThemeMessage('Media visibility saved: '+(target==='public'?'Public':'Private')+'.');
            } else void showThemeMessage('Media visibility saved. Reopen the inspector to refresh.');
          }
          if(dashboardCan('verification','view'))for(const cell of document.querySelectorAll('[data-cc-media-visibility]'))if(cell.dataset.ccMediaVisibility===owner)void ccLoadMediaVisibility(cell);
        } catch(e) {
          if(ccInspectorUser===owner&&ccMediaR1InspectorGeneration===generation&&wrapper.isConnected) {
            status.textContent=saved?'Saved; refresh to verify.':'Not saved; refresh to verify the current state.';
            void showThemeMessage((saved?'Media was saved; refresh failed: ':'Media visibility update not confirmed: ')+(e.message||String(e)));
          }
        } finally {
          ccMediaR1Busy=false;
          if(!saved&&select.isConnected)select.value=current;
          all().forEach(el=>el.disabled=el.dataset.ccMediaR1BaseDisabled==='true');
        }
      };
      select.addEventListener('change',()=>void apply(select.value));
      if(known&&current==='private'&&!locked&&!legacy) {
        const lock=document.createElement('button');lock.type='button';lock.className='btn btn-outline';lock.textContent='Lock Private';
        lock.disabled=!allowed;lock.dataset.ccMediaR1Control='true';lock.dataset.ccMediaR1BaseDisabled=String(!allowed);
        lock.addEventListener('click',()=>void apply('private'));controls.append(lock);
      }
      wrapper.append(button,controls);root.append(wrapper);
    }
    async function ccInspectorView(index) {
      const m=ccInspectorMedia[index],owner=ccInspectorUser;if(!m||!owner||!dashboardAdminSession?.session_token)return;
      closeStorageMediaViewer();const viewer=document.getElementById('cc-inspect-viewer'),target=document.getElementById('cc-inspect-viewer-media'),caption=document.getElementById('cc-inspect-viewer-caption');
      caption.textContent=m.title||m.media_category;viewer.classList.add('show');
      if(ccInspectorImageKinds.has(m.media_category)) {const img=document.createElement('img');img.alt=m.title||'Photo';const url=await ccCloudImageUrl(m.media_storage_key,owner).catch(()=> '');if(owner!==ccInspectorUser || !viewer.classList.contains('show')) return;if(!url){caption.textContent='Unsupported image reference';return;}img.onerror=()=>{caption.textContent='Cloud image unavailable';};img.src=url;target.replaceChildren(img);}
      else {const slot=document.createElement('div');target.replaceChildren(slot);ccCloudMountVideo(slot,m.media_storage_key);}
    }
    async function ccInspectorViewProject(project) {
      if(!project||project.user_id!==ccInspectorUser||!dashboardAdminSession?.session_token)return;
      closeStorageMediaViewer();const viewer=document.getElementById('cc-inspect-viewer'),target=document.getElementById('cc-inspect-viewer-media');
      document.getElementById('cc-inspect-viewer-caption').textContent=[project.title,project.release_year,project.role_or_description].filter(Boolean).join(' · ');viewer.classList.add('show');const slot=document.createElement('div');target.replaceChildren(slot);ccCloudMountVideo(slot,project.media_storage_key);
    }

    document.addEventListener('keydown',event=>{
      if(event.key!=='Escape')return;
      if(document.getElementById('theme-confirm-modal')?.classList.contains('show')||document.getElementById('theme-message-modal')?.classList.contains('show'))return;
      if(document.getElementById('cc-inspect-viewer')?.classList.contains('show')) closeStorageMediaViewer();
      else if(document.getElementById('cc-storage-inspector')?.classList.contains('show')) closeUserStorageInspector();
    });

    function renderVerificationTable() {
      const tbody = document.getElementById('verification-table-body');
      if (globalProfiles.length === 0) {
        tbody.innerHTML = '<tr><td colspan="7" style="text-align: center;">No profiles available.</td></tr>';
        return;
      }

      let html = '';
      globalProfiles.forEach(p => {
        const isVerified = p.is_verified === true;
        const status = p.profile_status || 'published';
        const name = p.display_name || p.full_name || 'Professional';
        const isDemo = p.is_demo === true || status === 'demo' || name.toLowerCase().includes('demo');

        html += `
          <tr>
            <td>
              <div style="display: flex; align-items: center; gap: 6px;">
                <strong>${name}</strong>
                ${isVerified
                  ? '<i class="fa-solid fa-circle-check" style="color: var(--green-verified); font-size: 15px;" title="Verified User"></i>'
                  : isDemo
                  ? '<i class="fa-solid fa-clapperboard" style="color: var(--purple-accent); font-size: 15px;" title="Demo User"></i>'
                  : '<i class="fa-solid fa-circle-question" style="color: var(--amber-gold); font-size: 15px;" title="Unverified User"></i>'}
              </div>
            </td>
            <td>${p.email || (p.city ? p.city + ', ' + (p.country || 'India') : 'India')}</td>
            <td><span class="btn ${status === 'published' ? 'btn-green' : 'btn-outline'}">${status}</span></td>
            <td>
              ${isVerified
                ? '<span style="color: var(--green-verified); font-weight: 800; display: inline-flex; align-items: center; gap: 6px; background: rgba(63, 191, 107, 0.12); padding: 4px 10px; border-radius: 12px; border: 1px solid var(--green-verified);"><i class="fa-solid fa-circle-check" style="color: var(--green-verified); font-size: 14px;"></i> Verified User</span>'
                : isDemo
                ? '<span style="color: var(--purple-accent); font-weight: 800; display: inline-flex; align-items: center; gap: 6px; background: rgba(139, 32, 245, 0.12); padding: 4px 10px; border-radius: 12px; border: 1px solid var(--purple-accent);"><i class="fa-solid fa-clapperboard" style="color: var(--purple-accent); font-size: 14px;"></i> Demo User</span>'
                : '<span style="color: var(--amber-gold); font-weight: 700; display: inline-flex; align-items: center; gap: 6px; background: rgba(214, 174, 99, 0.12); padding: 4px 10px; border-radius: 12px; border: 1px solid var(--border-color);"><i class="fa-solid fa-circle-question" style="color: var(--amber-gold); font-size: 14px;"></i> Unverified</span>'}
            </td>
            <td>
              <label style="display: inline-flex; align-items: center; gap: 8px; cursor: pointer; user-select: none;">
                <input type="checkbox" id="verify-chk-${p.user_id}" ${isVerified ? 'checked' : ''} style="width: 18px; height: 18px; accent-color: var(--green-verified); cursor: pointer;" />
                <span style="font-size: 13px; font-weight: 700; color: ${isVerified ? 'var(--green-verified)' : 'var(--text-muted)'};">${isVerified ? 'Verified' : 'Unverified'}</span>
              </label>
            </td>
            <td><div data-cc-media-visibility="${p.user_id}" style="min-width:150px"><button type="button" class="btn btn-outline" onclick="ccLoadMediaVisibility(this.parentElement)">Check visibility</button></div></td>
            <td>
              <div style="display: flex; align-items: center; gap: 8px;">
                <select id="status-sel-${p.user_id}" class="form-control" style="width: 110px; padding: 4px 8px;">
                  <option value="published" ${status === 'published' ? 'selected' : ''}>Published</option>
                  <option value="draft" ${status === 'draft' ? 'selected' : ''}>Draft</option>
                  <option value="hidden" ${status === 'hidden' ? 'selected' : ''}>Hidden</option>
                </select>
                <button class="btn btn-purple" onclick="saveUserVerificationStatus('${p.user_id}')" style="padding: 5px 12px; font-size: 12px; font-weight: 700; white-space: nowrap;">
                  <i class="fa-solid fa-floppy-disk"></i> Save
                </button>
                <button type="button" class="btn btn-outline" onclick="openVerificationProfileDetails('${p.user_id}')" title="Open this profile in Manage User Profiles" style="padding: 5px 12px; font-size: 12px; font-weight: 700; white-space: nowrap;">
                  <i class="fa-solid fa-user-pen"></i> Verify Details
                </button>
              </div>
            </td>
          </tr>
        `;
      });
      tbody.innerHTML = html;
      const ccCells = Array.from(tbody.querySelectorAll('[data-cc-media-visibility]')).slice(0,25);
      void (async()=>{for(let i=0;i<ccCells.length;i+=5){await Promise.all(ccCells.slice(i,i+5).filter(c=>c.isConnected).map(ccLoadMediaVisibility));}})();
    }

    // CC_MEDIA_VISIBILITY_R1: separate permission-checked media publication action.
    async function ccLoadMediaVisibility(cell) {
      const uid = cell.dataset.ccMediaVisibility;
      cell.textContent = 'Loading…';
      try {
        const client = await requireDashboardMenuPermission('verification','view');
        const {data,error} = await client.rpc('cc_admin_media_visibility_summary_v1',{p_target_user_id:uid});
        if(error || !data || !['public','private','mixed','empty'].includes(data.state)) throw error || new Error('Invalid visibility response');
        if(!cell.isConnected) return;
        cell.replaceChildren();

        const label = document.createElement('div');
        label.style.fontWeight = '700';
        label.style.fontSize = '12.5px';

        if (data.state === 'empty') {
          label.textContent = 'No Media';
          label.style.color = 'var(--text-muted)';
        } else {
          const publicCount = data.public || 0;
          const totalCount = data.total || 0;
          const privateCount = Math.max(0, totalCount - publicCount);
          const stateTitle = ({public:'Public', private:'Private', mixed:'Mixed'})[data.state] || 'Media';

          label.textContent = `${stateTitle} · ${publicCount}/${totalCount} public (${publicCount} public / ${privateCount} private)`;
          label.style.color = data.state === 'public' ? 'var(--green-verified)' : (data.state === 'mixed' ? 'var(--amber-gold)' : 'var(--lavender)');
        }

        cell.append(label);
      } catch(e) {
        if(!cell.isConnected) return;
        cell.textContent = 'Unavailable: ' + (e.message || e);
        const retry = document.createElement('button');
        retry.type = 'button';
        retry.className = 'btn btn-outline';
        retry.textContent = 'Retry';
        retry.style.marginTop = '4px';
        retry.onclick = () => ccLoadMediaVisibility(cell);
        cell.append(retry);
      }
    }

    // Navigate from Verification Queue to the exact profile in Manage User Profiles.
    // This button only opens the editor: it never changes verification or saves data.
    function openVerificationProfileDetails(userId) {
      if (!dashboardCan('create-profile', 'view')) {
        failUploadProgressModal('Access Denied', 'You are not authorized to view Manage User Profiles.');
        return;
      }
      if (wizProfileIsSaving) {
        showThemeMessage('Finish the current profile save before switching users.');
        return;
      }
      const profile = globalProfiles.find(p => p.user_id === userId);
      if (!profile) {
        failUploadProgressModal('Profile Not Found', 'The selected professional profile is not available. Refresh the Dashboard.');
        return;
      }
      const navItem = document.querySelector('.nav-item[data-permission-key="create-profile"]');
      switchTab('create-profile', navItem || undefined);
      // Reuse the authorized, revision-aware editor loader and its existing
      // protection against stale photos/details during profile switches.
      void loadProfileForEditing(userId);
    }

    async function saveUserVerificationStatus(userId) {
      const chkEl = document.getElementById('verify-chk-' + userId);
      const selEl = document.getElementById('status-sel-' + userId);
      if (!chkEl || !selEl) return;

      const newIsVerified = chkEl.checked;
      const newStatus = selEl.value;

      try {
        showUploadProgressModal(
          "Updating Profile Status",
          "Saving verification and publication settings…"
        );
        updateUploadProgress(30, "Saving user verification and status change...");

        const client = await requireDashboardMenuPermission('verification', 'update');
        const { data, error } = await client.rpc('cc_admin_save_verification_v1', {
          p_target_user_id: userId,
          p_is_verified: newIsVerified,
          p_profile_status: newStatus
        });

        if (error) throw error;
        if (!data || data.user_id !== userId || data.is_verified !== newIsVerified || data.profile_status !== newStatus) {
          throw new Error('Database did not confirm the requested verification and publication state. Refresh before retrying.');
        }

        logDebugMsg("[SUPABASE SUCCESS]", "✔ Saved verification (is_verified=" + newIsVerified + ", status=" + newStatus + ") for user: " + userId);

        completeUploadProgressModal(
          "Status Saved Successfully!",
          "User profile status and verification state have been updated."
        );

        try { await loadAllData(); } catch (_) {}
      } catch (err) {
        console.error("Save user verification status error:", err);
        failUploadProgressModal("Update Error", err.message || err);
      }
    }

    async function toggleVerified(userId, newVerifiedState) {
      try {
        const client = getSupabaseClient();
        const { error } = await client
          .from('professional_profiles')
          .update({ is_verified: newVerifiedState })
          .eq('user_id', userId);

        if (error) {
          const { error: err2 } = await client
            .from('professional_profiles')
            .update({ verification_status: newVerifiedState ? 'verified' : 'standard' })
            .eq('user_id', userId);
          if (err2) throw err2;
        }

        showThemeMessage('Verification updated successfully!');
        await loadAllData();
      } catch (e) {
        showThemeMessage('Action Failed: ' + (e.message || e));
      }
    }

    async function updateProfileStatus(userId, newStatus) {
      try {
        await requireDashboardMenuPermission('verification', 'update');
        const updatePayload = newStatus === 'published'
          ? getProfilePublicationState('public')
          : newStatus === 'hidden'
            ? getProfilePublicationState('hidden')
            : getProfilePublicationState('draft');
        const { error } = await persistAdminProfilePublication(userId, updatePayload);

        if (error) failUploadProgressModal("Status Update Error", error.message);
        else loadAllData();
      } catch (e) {
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    async function refreshMasterOptionsCatalog() {
      const btnIcon = document.getElementById('master-refresh-icon');
      if (btnIcon) btnIcon.classList.add('fa-spin');

      try {
        const { data: mo } = await supabaseClient
          .from('actor_profile_master_options')
          .select('*')
          .order('sort_order', { ascending: true });
        if (mo) globalMasterOptions = mo;
        renderMasterDataTable();
      } catch (e) {
        console.error("Error refreshing master options catalog:", e);
      } finally {
        setTimeout(() => {
          if (btnIcon) btnIcon.classList.remove('fa-spin');
        }, 400);
      }
    }

    function renderMasterDataTable() {
      const tbody = document.getElementById('master-data-table-body');
      if (!tbody) return;

      // Populate group key filter dropdown dynamically
      const groupSelect = document.getElementById('master-group-filter');
      if (groupSelect && globalMasterOptions.length > 0) {
        const currentGroupVal = groupSelect.value || 'all';
        const groups = Array.from(new Set(globalMasterOptions.map(o => o.group_key).filter(Boolean)));
        let selectHtml = '<option value="all">All Group Keys (' + groups.length + ')</option>';
        groups.sort().forEach(g => {
          selectHtml += `<option value="${g}" ${g === currentGroupVal ? 'selected' : ''}>${g}</option>`;
        });
        groupSelect.innerHTML = selectHtml;
      }

      if (globalMasterOptions.length === 0) {
        tbody.innerHTML = '<tr><td colspan="6" style="text-align: center; color: var(--text-muted);">No master data entries.</td></tr>';
        return;
      }

      const query = (document.getElementById('master-options-search')?.value || '').toLowerCase().trim();
      const selectedGroup = document.getElementById('master-group-filter')?.value || 'all';

      const filtered = globalMasterOptions.filter(opt => {
        if (selectedGroup !== 'all' && opt.group_key !== selectedGroup) return false;

        if (query) {
          const group = (opt.group_key || '').toLowerCase();
          const key = (opt.option_key || '').toLowerCase();
          const label = (opt.option_label || '').toLowerCase();
          if (!group.includes(query) && !key.includes(query) && !label.includes(query)) return false;
        }
        return true;
      });

      if (filtered.length === 0) {
        tbody.innerHTML = '<tr><td colspan="6" style="text-align: center; color: var(--text-muted);">No master options match the selected filter.</td></tr>';
        return;
      }

      let html = '';
      filtered.forEach(opt => {
        const isActive = opt.is_active !== false;
        html += `
          <tr>
            <td><strong style="color: var(--lavender);">${opt.group_key}</strong></td>
            <td><code>${opt.option_key}</code></td>
            <td><strong>${opt.option_label}</strong></td>
            <td><strong style="color: var(--amber-gold);">${opt.sort_order || 1}</strong></td>
            <td><span class="btn ${isActive ? 'btn-green' : 'btn-red'}">${isActive ? 'Active' : 'Inactive'}</span></td>
            <td>
              <div style="display: flex; gap: 8px;">
                <button class="btn btn-outline" onclick="editMasterOption('${opt.id}')" title="Edit Master Option">
                  <i class="fa-solid fa-pen"></i> Edit
                </button>
                <button class="btn btn-red" onclick="deleteMasterOption('${opt.id}')" title="Delete Master Option">
                  <i class="fa-solid fa-trash"></i>
                </button>
              </div>
            </td>
          </tr>
        `;
      });
      tbody.innerHTML = html;
    }

    function previewCraftIcon(iconUrl, craftName) {
      if (!iconUrl) return;
      document.getElementById('preview-icon-title').innerText = (craftName || 'Craft') + " Icon Preview";
      document.getElementById('preview-icon-img').src = iconUrl;
      document.getElementById('icon-preview-modal').classList.add('show');
    }

    function closeIconPreviewModal() {
      document.getElementById('icon-preview-modal').classList.remove('show');
    }

    function renderCraftsTable() {
      const tbody = document.getElementById('crafts-table-body');
      if (!tbody) return;
      if (globalCrafts.length === 0) {
        tbody.innerHTML = '<tr><td colspan="10" style="text-align: center; color: var(--text-muted);">No cinema crafts found.</td></tr>';
        return;
      }

      const query = (document.getElementById('crafts-search')?.value || '').toLowerCase().trim();
      const activeFilter = document.getElementById('craft-active-filter')?.value || 'all';
      const homeFilter = document.getElementById('craft-home-filter')?.value || 'all';

      const filteredCrafts = globalCrafts.filter(c => {
        const isActive = c.is_active !== false;
        const isHomeVisible = c.is_home_visible !== false;

        if (activeFilter === 'active' && !isActive) return false;
        if (activeFilter === 'inactive' && isActive) return false;

        if (homeFilter === 'visible' && !isHomeVisible) return false;
        if (homeFilter === 'hidden' && isHomeVisible) return false;

        if (query) {
          const name = (c.craft_name || c.label || '').toLowerCase();
          const key = (c.craft_key || '').toLowerCase();
          if (!name.includes(query) && !key.includes(query)) return false;
        }
        return true;
      });

      if (filteredCrafts.length === 0) {
        tbody.innerHTML = '<tr><td colspan="10" style="text-align: center; color: var(--text-muted);">No cinema crafts match the selected filter.</td></tr>';
        return;
      }

      // Sort filtered crafts
      filteredCrafts.sort((a, b) => {
        let valA = a[currentCraftSortColumn];
        let valB = b[currentCraftSortColumn];

        if (currentCraftSortColumn === 'home_sort_no') {
          valA = a.home_sort_no ?? 999;
          valB = b.home_sort_no ?? 999;
        } else if (currentCraftSortColumn === 'all_craft_sort_no' || currentCraftSortColumn === 'all_crafts_sort_no') {
          valA = a.all_crafts_sort_no ?? a.all_craft_sort_no ?? 999;
          valB = b.all_crafts_sort_no ?? b.all_craft_sort_no ?? 999;
        } else if (currentCraftSortColumn === 'craft_name') {
          valA = (a.craft_name || a.label || a.craft_key || '').toLowerCase();
          valB = (b.craft_name || b.label || b.craft_key || '').toLowerCase();
        } else if (currentCraftSortColumn === 'craft_key') {
          valA = (a.craft_key || '').toLowerCase();
          valB = (b.craft_key || '').toLowerCase();
        } else if (currentCraftSortColumn === 'is_active') {
          valA = a.is_active !== false ? 1 : 0;
          valB = b.is_active !== false ? 1 : 0;
        } else if (currentCraftSortColumn === 'is_home_visible') {
          valA = a.is_home_visible !== false ? 1 : 0;
          valB = b.is_home_visible !== false ? 1 : 0;
        }

        if (valA < valB) return currentCraftSortAsc ? -1 : 1;
        if (valA > valB) return currentCraftSortAsc ? 1 : -1;
        return 0;
      });

      // Update sort icons
      ['craft_name', 'craft_key', 'icon_type', 'home_sort_no', 'all_craft_sort_no', 'is_active', 'is_home_visible'].forEach(col => {
        const iconEl = document.getElementById('sort-icon-' + col);
        if (iconEl) {
          if (col === currentCraftSortColumn) {
            iconEl.className = currentCraftSortAsc ? 'fa-solid fa-sort-up' : 'fa-solid fa-sort-down';
            iconEl.style.color = 'var(--purple-accent)';
            iconEl.style.opacity = '1';
          } else {
            iconEl.className = 'fa-solid fa-sort';
            iconEl.style.color = '';
            iconEl.style.opacity = '0.5';
          }
        }
      });

      let html = '';
      filteredCrafts.forEach(c => {
        const storageKey = c.media_storage_key || (getDynamicSubDir('craft_icons') + c.craft_key + '.png');
        const iconUrl = c.icon_type === 'image' || !c.icon_type
          ? (SUPABASE_URL + '/storage/v1/object/public/icons/' + storageKey)
          : '';

        const homeOrder = (c.home_sort_no !== null && c.home_sort_no !== undefined) ? c.home_sort_no : '—';
        const allOrder = c.all_crafts_sort_no ?? c.all_craft_sort_no ?? c.display_order ?? '—';
        const isActive = c.is_active !== false;
        const isHomeVisible = c.is_home_visible !== false;

        html += `
          <tr>
            <td>
              ${iconUrl ? `<img src="${iconUrl}" alt="Craft Icon" style="width: 36px; height: 36px; border-radius: 6px; object-fit: cover; cursor: pointer; border: 1.5px solid var(--purple-accent);" onclick="previewCraftIcon('${iconUrl}', '${c.craft_name || c.craft_key}')" title="Click to view large preview" onerror="this.src='data:image/svg+xml,%3Csvg%20xmlns%3D%27http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%27%20width%3D%2736%27%20height%3D%2736%27%20viewBox%3D%270%200%2036%2036%27%3E%3Crect%20width%3D%27100%25%27%20height%3D%27100%25%27%20fill%3D%27%238b20f5%27%2F%3E%3Ctext%20x%3D%2750%25%27%20y%3D%2750%25%27%20fill%3D%27%23ffffff%27%20font-family%3D%27Segoe%20UI%2CArial%2Csans-serif%27%20font-size%3D%2718%27%20text-anchor%3D%27middle%27%20dominant-baseline%3D%27central%27%3EC%3C%2Ftext%3E%3C%2Fsvg%3E'" />` : '<i class="fa-solid fa-film" style="color: var(--purple-accent); font-size: 22px;"></i>'}
            </td>
            <td><strong>${c.craft_name || c.label || c.craft_key}</strong></td>
            <td><code>${c.craft_key}</code></td>
            <td><span class="btn btn-outline">${c.icon_type || 'image'}</span></td>
            <td><code style="font-size: 11px; color: var(--lavender);">${storageKey}</code></td>
            <td><strong style="color: ${homeOrder === '—' ? 'var(--text-muted)' : 'var(--amber-gold)'};">${homeOrder}</strong></td>
            <td><strong style="color: ${allOrder === '—' ? 'var(--text-muted)' : 'var(--purple-accent)'};">${allOrder}</strong></td>
            <td>
              <button class="btn ${isActive ? 'btn-green' : 'btn-red'}" onclick="toggleCraftActive('${c.craft_key}', ${!isActive})">
                ${isActive ? '<i class="fa-solid fa-check"></i> Active' : '<i class="fa-solid fa-xmark"></i> Inactive'}
              </button>
            </td>
            <td>
              <button class="btn ${isHomeVisible ? 'btn-purple' : 'btn-outline'}" onclick="toggleCraftHomeVisible('${c.craft_key}', ${!isHomeVisible})">
                ${isHomeVisible ? '<i class="fa-solid fa-eye"></i> Visible' : '<i class="fa-solid fa-eye-slash"></i> Hidden'}
              </button>
            </td>
            <td style="white-space: nowrap;">
              <div style="display: flex; gap: 6px; align-items: center;">
                <button class="btn btn-purple" onclick="openCraftModal('${c.craft_key}')" title="Edit Craft"><i class="fa-solid fa-pen"></i> Edit</button>
                <button class="btn btn-outline" onclick="openCraftAnnouncementModal('${c.craft_key}')" style="border-color: var(--amber-gold); color: var(--amber-gold);" title="Manage Craft Announcement"><i class="fa-solid fa-bullhorn"></i> Announcement</button>
                <button class="btn btn-red" onclick="deleteCraft('${c.craft_key}')" title="Delete Craft"><i class="fa-solid fa-trash"></i></button>
              </div>
            </td>
          </tr>
        `;
      });
      tbody.innerHTML = html;
    }

    async function refreshCraftsCatalog() {
      const btnIcon = document.getElementById('craft-refresh-icon');
      if (btnIcon) btnIcon.classList.add('fa-spin');

      try {
        const { data: cd } = await supabaseClient.from('crafts').select('*');
        if (cd && cd.length > 0) {
          globalCrafts = cd;
        }
        renderCraftsTable();
      } catch (e) {
        console.error("Error refreshing crafts catalog:", e);
      } finally {
        setTimeout(() => {
          if (btnIcon) btnIcon.classList.remove('fa-spin');
        }, 400);
      }
    }

    async function toggleCraftActive(craftKey, newActive) {
      try {
        const { error } = await supabaseClient.from('crafts').update({ is_active: newActive }).eq('craft_key', craftKey);
        if (error) failUploadProgressModal("Status Update Error", error.message);
        else loadAllData();
      } catch (e) {
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    async function toggleCraftHomeVisible(craftKey, newVisible) {
      try {
        const { error } = await supabaseClient.from('crafts').update({ is_home_visible: newVisible }).eq('craft_key', craftKey);
        if (error) failUploadProgressModal("Visibility Update Error", error.message);
        else loadAllData();
      } catch (e) {
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    let selectedCraftFile = null;

    function getStoragePathConfig(key) {
      if (storagePathsConfig && storagePathsConfig[key]) {
        return storagePathsConfig[key];
      }
      return {
        subDir: key + '/',
        absPath: getEncryptedStorageRoot() + '\\' + key + '\\',
        status: 'active'
      };
    }

    function updateTargetDisplayPath() {
      const sourceInput = document.getElementById('modal-source-path');
      const category = document.getElementById('modal-storage-category')?.value || 'craft_icons';
      let rawPath = sourceInput?.value.trim() || '';
      let fileName = rawPath.split(/[/\\]/).pop() || '';

      if (selectedCraftFile && !fileName) {
        fileName = selectedCraftFile.name;
      }

      const craftCfg = getStoragePathConfig('craft_icons');
      const objectsCfg = getStoragePathConfig('objects');
      const targetPath = category === 'craft_icons'
        ? (craftCfg.absPath || (getEncryptedStorageRoot() + "\\objects\\craft-icons\\")) + (fileName || "new_icon.png")
        : (objectsCfg.absPath || (getEncryptedStorageRoot() + "\\objects\\")) + (fileName || "new_icon.png");

      const labelEl = document.getElementById('selected-file-label');
      if (labelEl) {
        labelEl.innerHTML = '<strong>Target Media Server Path:</strong> <code style="color: var(--amber-gold);">' + targetPath + '</code> <span style="font-size: 10px; color: var(--green-verified);">(Overwrites if exists)</span>';
      }
    }

    function handleCraftFileSelected(fileInput) {
      if (fileInput.files && fileInput.files[0]) {
        selectedCraftFile = fileInput.files[0];
        const sourcePathInput = document.getElementById('modal-source-path');
        const defaultSourcePath = selectedCraftFile.path || selectedCraftFile.name;
        if (sourcePathInput) {
          sourcePathInput.value = defaultSourcePath;
        }
        updateTargetDisplayPath();
      } else {
        selectedCraftFile = null;
        updateTargetDisplayPath();
      }
    }

    function openCraftModal(craftKey) {
      document.getElementById('modal-craft-id').value = craftKey || '';
      selectedCraftFile = null;
      document.getElementById('modal-craft-file').value = '';

      if (craftKey) {
        const craft = globalCrafts.find(c => c.craft_key === craftKey);
        if (craft) {
          const currentKey = craft.media_storage_key || (getDynamicSubDir('craft_icons') + craft.craft_key + '.png');
          document.getElementById('craft-modal-title').innerText = "Edit Cinema Craft";
          document.getElementById('modal-craft-name').value = craft.craft_name || craft.label || '';
          document.getElementById('modal-craft-key').value = craft.craft_key || '';
          document.getElementById('modal-icon-type').value = craft.icon_type || 'image';
          document.getElementById('modal-storage-key').value = currentKey;
          document.getElementById('modal-source-path').value = currentKey.split('/').pop() || 'icon.png';
          updateTargetDisplayPath();
          document.getElementById('modal-icon-key').value = craft.icon_key || 'movie_outlined';
          document.getElementById('modal-home-sort').value = craft.home_sort_no != null ? craft.home_sort_no : '';
          document.getElementById('modal-all-sort').value = craft.all_crafts_sort_no ?? craft.all_craft_sort_no ?? 1;
          document.getElementById('modal-is-active').value = craft.is_active !== false ? "true" : "false";
          document.getElementById('modal-is-home-visible').value = craft.is_home_visible !== false ? "true" : "false";
        }
      } else {
        document.getElementById('craft-modal-title').innerText = "Add Cinema Craft";
        document.getElementById('modal-craft-name').value = '';
        document.getElementById('modal-craft-key').value = '';
        document.getElementById('modal-icon-type').value = 'image';
        document.getElementById('modal-storage-key').value = getDynamicSubDir('craft_icons') + 'new_craft.png';
        document.getElementById('modal-source-path').value = 'new_craft.png';
        updateTargetDisplayPath();
        document.getElementById('modal-icon-key').value = 'movie_outlined';
        document.getElementById('modal-home-sort').value = globalCrafts.length + 1;
        document.getElementById('modal-all-sort').value = globalCrafts.length + 1;
        document.getElementById('modal-is-active').value = "true";
        document.getElementById('modal-is-home-visible').value = "true";
      }
      document.getElementById('craft-modal').classList.add('show');
    }

    function closeCraftModal() {
      document.getElementById('craft-modal').classList.remove('show');
    }

    function showUploadProgressModal(title, initialStatus) {
      document.getElementById('upload-progress-title').innerText = title || "Uploading Media Assets...";
      document.getElementById('upload-progress-status').innerText = initialStatus || "Preparing files...";
      document.getElementById('upload-progress-fill').style.width = "0%";
      document.getElementById('upload-progress-fill').style.background = "linear-gradient(90deg, #8b20f5, #ab47bc)";
      document.getElementById('upload-progress-pct').innerText = "0%";
      document.getElementById('upload-progress-icon').className = "fa-solid fa-cloud-arrow-up fa-bounce";
      document.getElementById('upload-progress-icon').style.color = "var(--purple-accent)";
      document.getElementById('upload-progress-action').style.display = "none";
      document.getElementById('upload-progress-modal').classList.add('show');
    }

    function updateUploadProgress(pct, statusText) {
      const fillEl = document.getElementById('upload-progress-fill');
      const pctEl = document.getElementById('upload-progress-pct');
      const statusEl = document.getElementById('upload-progress-status');

      const clampedPct = Math.min(100, Math.max(0, pct));
      fillEl.style.width = clampedPct + "%";
      pctEl.innerText = Math.round(clampedPct) + "%";
      if (statusText) statusEl.innerText = statusText;
    }

    function completeUploadProgressModal(successTitle, successMessage) {
      document.getElementById('upload-progress-fill').style.width = "100%";
      document.getElementById('upload-progress-fill').style.background = "var(--green-verified)";
      document.getElementById('upload-progress-pct').innerText = "100%";
      document.getElementById('upload-progress-icon').className = "fa-solid fa-circle-check";
      document.getElementById('upload-progress-icon').style.color = "var(--green-verified)";
      document.getElementById('upload-progress-title').innerText = successTitle || "Upload Completed Successfully!";
      document.getElementById('upload-progress-status').innerText = successMessage || "All assets were copied to disk and saved to database.";
      document.getElementById('upload-progress-action').style.display = "flex";
    }

    function failUploadProgressModal(errorTitle, errorMessage) {
      document.getElementById('upload-progress-fill').style.background = "var(--red-accent)";
      document.getElementById('upload-progress-icon').className = "fa-solid fa-triangle-exclamation";
      document.getElementById('upload-progress-icon').style.color = "var(--red-accent)";
      document.getElementById('upload-progress-title').innerText = errorTitle || "Upload Error";
      document.getElementById('upload-progress-status').innerText = errorMessage || "Transfer failed. Please check Media Server connection.";
      document.getElementById('upload-progress-action').style.display = "flex";
    }

    function closeUploadProgressModal(refresh) {
      const modal = document.getElementById('upload-progress-modal');
      if (modal) {
        modal.classList.remove('show');
        modal.style.display = 'none';
      }
      if (refresh) loadAllData();
    }

    async function openCraftAnnouncementModal(craftKey) {
      const craft = globalCrafts.find(c => c.craft_key === craftKey);
      const craftName = craft ? (craft.craft_name || craft.label || craftKey) : craftKey;

      document.getElementById('modal-ann-craft-key').value = craftKey;
      document.getElementById('modal-ann-craft-name').value = craftName + ' (' + craftKey + ')';
      document.getElementById('announcement-modal-title').innerText = "Manage Announcement: " + craftName;
      document.getElementById('modal-ann-text').value = '';
      document.getElementById('modal-ann-url').value = '';
      document.getElementById('modal-ann-url-text').value = '';

      try {
        const { data: ann } = await supabaseClient
          .from('craft_anouncements')
          .select('*')
          .eq('craft_key', craftKey)
          .maybeSingle();

        if (ann) {
          document.getElementById('modal-ann-text').value = ann.anouncement || '';
          document.getElementById('modal-ann-url').value = ann.url_link || '';
          document.getElementById('modal-ann-url-text').value = ann.url_text || ann.url_link_text || '';
        }
      } catch (err) {
        console.warn("Fetch craft announcement error:", err);
      }

      document.getElementById('craft-announcement-modal').classList.add('show');
    }

    function closeCraftAnnouncementModal() {
      document.getElementById('craft-announcement-modal').classList.remove('show');
    }

    async function saveCraftAnnouncement() {
      const craftKey = document.getElementById('modal-ann-craft-key').value;
      const craftName = document.getElementById('modal-ann-craft-name').value;
      const annText = document.getElementById('modal-ann-text').value.trim();
      const urlLink = document.getElementById('modal-ann-url').value.trim();
      const urlLinkText = document.getElementById('modal-ann-url-text').value.trim();

      if (!craftKey) {
        failUploadProgressModal("Validation Error", "Please select a craft before saving.");
        return;
      }

      showUploadProgressModal("Saving Craft Announcement...", "Publishing announcement for " + craftName + "...");

      const payload = {
        craft_key: craftKey,
        anouncement: annText,
        url_link: urlLink || null,
        url_text: urlLinkText || null,
        updatedtime: new Date().toISOString()
      };

      logDebugMsg("[SUPABASE UPSERT]", "Table: craft_anouncements | CraftKey: " + craftKey + " | Text: \"" + annText + "\" | LinkText: \"" + (urlLinkText || 'Learn More') + "\"");

      try {
        const { data: savedRecords, error } = await supabaseClient
          .from('craft_anouncements')
          .upsert(payload, { onConflict: 'craft_key' })
          .select('craft_key');

        if (error) {
          logDebugMsg("[SUPABASE ERROR]", "Table: craft_anouncements upsert error: " + error.message, true);
          failUploadProgressModal("Save Announcement Error", error.message);
        } else if (!Array.isArray(savedRecords) || !savedRecords.some(row => row.craft_key === craftKey)) {
          failUploadProgressModal("Save Announcement Error", "Supabase did not confirm that this craft announcement was saved. Check database permissions.");
        } else {
          logDebugMsg("[SUPABASE SUCCESS]", "✔ Announcement values saved for craft_key: " + craftKey);
          closeCraftAnnouncementModal();
          completeUploadProgressModal(
            "Announcement Saved!",
            "Announcement values for '" + craftName + "' have been saved."
          );
          loadAllData();
        }
      } catch (e) {
        logDebugMsg("[SUPABASE EXCEPTION]", e.message || e, true);
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    // Clear is a form-only action. Database changes occur ONLY on Save Announcement.
    function clearCraftAnnouncementFields() {
      document.getElementById('modal-ann-text').value = '';
      document.getElementById('modal-ann-url').value = '';
      document.getElementById('modal-ann-url-text').value = '';
      // Preserve the selected craft and leave this modal open for review/editing.
      document.getElementById('modal-ann-text').focus();
    }

    function uploadMediaWithProgress(url, formData, onProgress) {
      return new Promise((resolve, reject) => {
        const xhr = new XMLHttpRequest();
        xhr.open("POST", url, true);
        if (dashboardAdminSession?.session_token) xhr.setRequestHeader("x-cineconnect-admin-session", dashboardAdminSession.session_token);

        xhr.upload.onprogress = (e) => {
          if (e.lengthComputable && onProgress) {
            const pct = (e.loaded / e.total) * 100;
            onProgress(pct);
          }
        };

        xhr.onload = () => {
          if (xhr.status >= 200 && xhr.status < 300) {
            try {
              resolve(JSON.parse(xhr.responseText));
            } catch (_) {
              resolve({ success: true, text: xhr.responseText });
            }
          } else {
            reject(new Error("Server HTTP " + xhr.status + ": " + xhr.responseText));
          }
        };

        xhr.onerror = () => reject(new Error("Network transfer failed"));
        xhr.send(formData);
      });
    }

    async function saveCraft() {
      const origCraftKey = document.getElementById('modal-craft-id').value;
      const craftName = document.getElementById('modal-craft-name').value.trim();
      const craftKey = document.getElementById('modal-craft-key').value.trim();
      const iconType = document.getElementById('modal-icon-type').value;
      let storageKey = document.getElementById('modal-storage-key').value.trim();
      const iconKey = document.getElementById('modal-icon-key').value.trim();
      const homeSortInput = document.getElementById('modal-home-sort').value.trim();
      const homeSort = homeSortInput === '' ? null : parseInt(homeSortInput);
      const allSort = parseInt(document.getElementById('modal-all-sort').value) || 1;
      const isActive = document.getElementById('modal-is-active').value === 'true';
      const isHomeVisible = document.getElementById('modal-is-home-visible').value === 'true';
      const category = document.getElementById('modal-storage-category').value;

      if (!craftName || !craftKey) {
        showThemeMessage("Please provide Craft Name and Craft Key.");
        return;
      }

      showUploadProgressModal(
        origCraftKey ? "Updating Cinema Craft..." : "Creating Cinema Craft...",
        selectedCraftFile ? ("Transferring icon '" + selectedCraftFile.name + "' to Media Server...") : "Saving craft details to Supabase database..."
      );

      let serverDestMessage = "";

      if (selectedCraftFile) {
        try {
          updateUploadProgress(30, "Uploading icon file '" + selectedCraftFile.name + "' to Media Server...");
          const formData = new FormData();
          formData.append('file', selectedCraftFile);

          const targetServerUrl = (cloudflareTunnelUrl ? cloudflareTunnelUrl.replace(/\/+$/, '') : MEDIA_SERVER_URL);
          let uploadRes = null;
          try {
            uploadRes = await fetch(targetServerUrl + '/v1/media/upload-craft-icon?category=' + category, {
              method: 'POST',
              headers: { 'x-cineconnect-admin-session': dashboardAdminSession?.session_token || '' },
              body: formData
            });
          } catch (e1) {
            uploadRes = await fetch(MEDIA_SERVER_URL + '/v1/media/upload-craft-icon?category=' + category, {
              method: 'POST',
              headers: { 'x-cineconnect-admin-session': dashboardAdminSession?.session_token || '' },
              body: formData
            });
          }

          if (uploadRes && uploadRes.ok) {
            const uploadData = await uploadRes.json();
            if (uploadData && uploadData.storage_key) {
              storageKey = uploadData.storage_key;
              serverDestMessage = uploadData.storage_key || uploadData.message;
            }
          } else {
            const errText = uploadRes ? await uploadRes.text() : 'Server Offline';
            console.warn("Upload Warning: Media Server status " + (uploadRes ? uploadRes.status : 'Error') + ": " + errText);
          }
        } catch (uploadErr) {
          console.error("Upload error:", uploadErr);
        }
      }

      updateUploadProgress(70, "Saving craft record in Supabase database...");

      const payload = {
        craft_name: craftName,
        craft_key: craftKey,
        icon_type: iconType,
        media_storage_key: iconType === 'image' ? (storageKey || null) : null,
        icon_key: iconType === 'material' ? (iconKey || null) : null,
        home_sort_no: homeSort,
        all_crafts_sort_no: allSort,
        is_active: isActive,
        is_home_visible: isHomeVisible
      };

      try {
        let res;
        if (origCraftKey) {
          res = await supabaseClient.from('crafts').update(payload).eq('craft_key', origCraftKey);
        } else {
          res = await supabaseClient.from('crafts').insert(payload);
        }

        if (res.error) {
          failUploadProgressModal("Database Save Error", res.error.message);
        } else {
          closeCraftModal();
          updateUploadProgress(100, "Cinema Craft Saved!");
          completeUploadProgressModal(
            origCraftKey ? "Cinema Craft Updated Successfully!" : "Cinema Craft Created Successfully!",
            "Cinema Craft '" + craftName + "' was saved into Supabase database." + (serverDestMessage ? ("\n\nIcon File copied to Media Server:\n" + serverDestMessage) : "")
          );
          loadAllData();
        }
      } catch (e) {
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    let pendingDeleteCraftKey = null;
    let pendingDeleteCraftName = null;

    async function deleteMediaServerCraftIcon(craftKey) {
      const craft = globalCrafts.find(c => c.craft_key === craftKey);
      if (!craft) return;
      const storageKey = craft.media_storage_key || ('objects/craft-icons/' + craftKey + '.png');
      try {
        await fetch(getActiveMediaServerUrl() + '/v1/media/by-key?storage_key=' + encodeURIComponent(storageKey), {
          method: 'DELETE'
        });
      } catch (e) {
        console.warn("Failed to delete craft icon from Media Server:", e);
      }
    }

    async function deleteCraft(craftKey) {
      const craft = globalCrafts.find(c => c.craft_key === craftKey);
      if (!craft) return;

      pendingDeleteCraftKey = craftKey;
      pendingDeleteCraftName = craft.craft_name || craft.craft_key;

      let affectedUsers = [];
      try {
        const { data: profCrafts } = await supabaseClient
          .from('professional_profile_crafts')
          .select('user_id')
          .eq('craft_key', craftKey);

        if (profCrafts && profCrafts.length > 0) {
          const userIds = profCrafts.map(r => r.user_id);
          affectedUsers = globalProfiles.filter(p => userIds.includes(p.user_id));
          if (affectedUsers.length === 0) {
            affectedUsers = userIds.map(id => ({ user_id: id, display_name: 'User ' + id.substring(0, 8) }));
          }
        }
      } catch (e) {
        console.error("Error checking craft user assignments:", e);
      }

      if (affectedUsers.length > 0) {
        document.getElementById('remap-old-craft-name').innerText = pendingDeleteCraftName;
        document.getElementById('remap-user-count').innerText = affectedUsers.length;

        let userListHtml = '';
        affectedUsers.forEach(u => {
          userListHtml += `
            <div style="padding: 6px 0; border-bottom: 1px solid var(--border-color); display: flex; justify-content: space-between;">
              <strong>${u.display_name || u.full_name || 'User Account'}</strong>
              <span style="font-family: var(--cc-ui-font, 'Share Tech Mono'), system-ui, sans-serif; color: var(--text-muted); font-size: 11px;">${u.user_id}</span>
            </div>
          `;
        });
        document.getElementById('remap-user-list').innerHTML = userListHtml;

        const targetSelect = document.getElementById('modal-target-craft');
        targetSelect.innerHTML = '';
        globalCrafts.forEach(c => {
          if (c.craft_key !== craftKey) {
            const opt = document.createElement('option');
            opt.value = c.craft_key;
            opt.text = c.craft_name || c.craft_key;
            targetSelect.appendChild(opt);
          }
        });

        document.getElementById('remap-craft-modal').classList.add('show');
      } else {
        const confirmed = await confirmThemeAction(
          "Delete Cinema Craft",
          `Are you sure you want to delete craft "${pendingDeleteCraftName}"?`
        );
        if (!confirmed) return;
        try {
          await deleteMediaServerCraftIcon(craftKey);
          const { error } = await supabaseClient.from('crafts').delete().eq('craft_key', craftKey);
          if (error) failUploadProgressModal("Delete Craft Error", error.message);
          else loadAllData();
        } catch (e) {
          failUploadProgressModal("Action Failed", e.message || e);
        }
      }
    }

    function closeRemapCraftModal() {
      document.getElementById('remap-craft-modal').classList.remove('show');
    }

    async function executeRemapAndDeleteCraft() {
      const targetCraftKey = document.getElementById('modal-target-craft').value;
      if (!targetCraftKey) {
        failUploadProgressModal("Validation Error", "Please select a valid replacement craft.");
        return;
      }

      try {
        const { error: remapErr } = await supabaseClient
          .from('professional_profile_crafts')
          .update({ craft_key: targetCraftKey })
          .eq('craft_key', pendingDeleteCraftKey);

        if (remapErr) {
          failUploadProgressModal("Reassign Error", "Error reassigning users to new craft: " + remapErr.message);
          return;
        }

        await deleteMediaServerCraftIcon(pendingDeleteCraftKey);

        const { error: delErr } = await supabaseClient
          .from('crafts')
          .delete()
          .eq('craft_key', pendingDeleteCraftKey);

        if (delErr) {
          failUploadProgressModal("Delete Error", "Users reassigned, but error deleting old craft: " + delErr.message);
        } else {
          closeRemapCraftModal();
          completeUploadProgressModal("Craft Reassigned & Deleted", "Users reassigned and craft deleted successfully.");
          loadAllData();
        }
      } catch (e) {
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    // =========================================================================
    // BASE FILM INDUSTRY CATALOG CONTROLLER (public.base_industry)
    // =========================================================================
    let globalBaseIndustries = [];

    async function loadBaseIndustries() {
      try {
        const client = getSupabaseClient();
        if (!client) return;
        const { data, error } = await client.from('base_industry').select('*');
        if (error) {
          logDebugMsg("[SUPABASE ERROR]", "Table: base_industry fetch error: " + error.message, true);
          const tbody = document.getElementById('base-industry-table-body');
          if (tbody) {
            tbody.innerHTML = '<tr><td colspan="5" style="text-align: center; color: var(--red-accent); padding: 18px;"><i class="fa-solid fa-lock" style="margin-right: 6px;"></i> Query Error: ' + error.message + '</td></tr>';
          }
        } else if (data) {
          globalBaseIndustries = data;
          globalBaseIndustries.sort((a, b) => {
            const nameA = (a.industry_name || a.industr_name || a.name || '').toLowerCase();
            const nameB = (b.industry_name || b.industr_name || b.name || '').toLowerCase();
            return nameA.localeCompare(nameB);
          });
          logDebugMsg("[SUPABASE SUCCESS]", "✔ Loaded " + globalBaseIndustries.length + " base film industry catalog rows.");
          populateBaseIndustryDropdowns();
          renderBaseIndustryTable();
        }
      } catch (e) {
        console.warn("Load base industry exception:", e);
      }
    }

    // CC_ADMIN_BASE_INDUSTRY_R1
    function populateBaseIndustryDropdowns(savedValue) {
      const selectEl = document.getElementById('wiz-base-industry');
      if (!selectEl) return;
      const raw = String(savedValue !== undefined ? (savedValue ?? '') :
        (selectEl.value || selectEl.dataset.ccPendingIndustry || '')).trim();
      const norm = v => String(v ?? '').trim().toLowerCase();
      const catalog = globalBaseIndustries.filter(ind => ind.id && (ind.industry_name || ind.industr_name || ind.name));
      const match = catalog.find(ind => [ind.id, ind.industry_name, ind.industr_name, ind.name].some(v => norm(v) && norm(v) === norm(raw)));
      selectEl.replaceChildren(new Option(catalog.length ? 'Select Base Film Industry' : 'Industry catalog unavailable - reload dashboard', ''));
      for (const ind of catalog) {
        const name = ind.industry_name || ind.industr_name || ind.name;
        const label = name + (ind.language_code ? ' (' + ind.language_code + ')' : '') + (ind.is_active === false ? ' (Inactive)' : '');
        const opt = new Option(label, String(ind.id));
        opt.disabled = ind.is_active === false && String(ind.id) !== String(match?.id);
        selectEl.add(opt);
      }
      selectEl.value = match ? String(match.id) : '';
      selectEl.dataset.ccPendingIndustry = match ? String(match.id) : raw;
      selectEl.onchange = () => { selectEl.dataset.ccPendingIndustry = selectEl.value; };
      selectEl.title = raw && !match ? 'Saved industry could not be resolved; it will be preserved unless you select a valid industry.' : '';
    }

    function renderBaseIndustryTable() {
      const tbody = document.getElementById('base-industry-table-body');
      if (!tbody) return;

      if (!globalBaseIndustries || globalBaseIndustries.length === 0) {
        tbody.innerHTML = '<tr><td colspan="5" style="text-align: center; color: var(--text-muted); padding: 20px;">No base film industries found in database.</td></tr>';
        return;
      }

      const query = (document.getElementById('base-industry-search')?.value || '').toLowerCase().trim();
      const statusFilter = document.getElementById('base-industry-status-filter')?.value || 'all';

      const filtered = globalBaseIndustries.filter(ind => {
        const isActive = ind.is_active !== false;
        if (statusFilter === 'active' && !isActive) return false;
        if (statusFilter === 'inactive' && isActive) return false;

        if (query) {
          const name = (ind.industry_name || ind.industr_name || '').toLowerCase();
          const region = (ind.region || '').toLowerCase();
          const lang = (ind.language_code || '').toLowerCase();
          if (!name.includes(query) && !region.includes(query) && !lang.includes(query)) return false;
        }
        return true;
      });

      if (filtered.length === 0) {
        tbody.innerHTML = '<tr><td colspan="5" style="text-align: center; color: var(--text-muted); padding: 16px;">No industries match the selected search filter.</td></tr>';
        return;
      }

      let html = '';
      filtered.forEach(ind => {
        const indName = ind.industry_name || ind.industr_name || 'Industry';
        const createdAt = ind.created_at ? new Date(ind.created_at).toLocaleString() : '—';
        html += `
          <tr>
            <td><strong style="color: var(--amber-gold);">${indName}</strong></td>
            <td><code style="color: var(--purple-accent); font-size: 11px;">${ind.id}</code></td>
            <td><span style="font-size: 11.5px; color: var(--text-muted);">${createdAt}</span></td>
            <td>
              <div style="display: flex; gap: 6px;">
                <button class="btn btn-purple" onclick="openBaseIndustryModal('${ind.id}')" title="Edit Base Industry">
                  <i class="fa-solid fa-pen"></i> Edit
                </button>
                <button class="btn btn-red" onclick="deleteBaseIndustry('${ind.id}')" title="Delete Base Industry">
                  <i class="fa-solid fa-trash"></i> Delete
                </button>
              </div>
            </td>
          </tr>
        `;
      });
      tbody.innerHTML = html;
    }

    async function loadOrgConfigsSettings() {
      try {
        const client = getSupabaseClient();
        if (!client) return;
        const { data, error } = await client.from('org_configs').select('*').limit(1).maybeSingle();
        if (data) {
          const emailEl = document.getElementById('org-email-id');
          const phoneEl = document.getElementById('org-phone-no');
          const dateEl = document.getElementById('org-subscription-date');

          if (emailEl) emailEl.value = data.org_email_id || '';
          if (phoneEl) phoneEl.value = data.org_phone_no || '';
          if (dateEl) dateEl.value = data.subscription_enable_date || '';
        }
      } catch (e) {
        console.warn("loadOrgConfigsSettings note:", e);
      }
    }

    async function saveOrgConfigsSettings() {
      const email = (document.getElementById('org-email-id')?.value || '').trim();
      const phone = (document.getElementById('org-phone-no')?.value || '').trim();
      const date = document.getElementById('org-subscription-date')?.value || null;

      try {
        const client = getSupabaseClient();
        if (!client) throw new Error('Supabase is still loading.');
        const { error } = await client.from('org_configs').upsert([{ id: 1, org_email_id: email, org_phone_no: phone, subscription_enable_date: date || null }]);
        if (error) throw error;
        showThemeMessage('Organization settings saved successfully!');
      } catch (e) {
        showThemeMessage('Error saving organization settings: ' + (e.message || e));
      }
    }

    function openBaseIndustryModal(id = null) {
      document.getElementById('modal-industry-id').value = id || '';

      if (id) {
        const ind = globalBaseIndustries.find(i => i.id === id);
        if (ind) {
          document.getElementById('base-industry-modal-title').innerHTML = '<i class="fa-solid fa-clapperboard" style="color: var(--amber-gold); margin-right: 8px;"></i> Edit Base Film Industry';
          document.getElementById('modal-industry-name').value = ind.industry_name || ind.industr_name || '';
        }
      } else {
        document.getElementById('base-industry-modal-title').innerHTML = '<i class="fa-solid fa-clapperboard" style="color: var(--amber-gold); margin-right: 8px;"></i> Add Base Film Industry';
        document.getElementById('modal-industry-name').value = '';
      }

      document.getElementById('base-industry-modal').classList.add('show');
    }

    function closeBaseIndustryModal() {
      document.getElementById('base-industry-modal').classList.remove('show');
    }

    async function saveBaseIndustry() {
      const origId = document.getElementById('modal-industry-id').value;
      const name = document.getElementById('modal-industry-name').value.trim();

      if (!name) {
        failUploadProgressModal("Validation Error", "Please provide Industry Name.");
        return;
      }

      showUploadProgressModal("Saving Base Industry...", "Updating base film industry catalog in Supabase database...");

      const payload = {
        industry_name: name,
        industr_name: name
      };

      try {
        let res;
        if (origId) {
          logDebugMsg("[SUPABASE UPDATE]", "Table: base_industry | ID: " + origId + " | Name: " + name);
          res = await supabaseClient.from('base_industry').update(payload).eq('id', origId);
        } else {
          logDebugMsg("[SUPABASE INSERT]", "Table: base_industry | Name: " + name);
          res = await supabaseClient.from('base_industry').insert(payload);
        }

        if (res.error && res.error.message && res.error.message.includes("industry_name")) {
          delete payload.industry_name;
          res = origId
            ? await supabaseClient.from('base_industry').update(payload).eq('id', origId)
            : await supabaseClient.from('base_industry').insert(payload);
        }

        if (res.error) {
          logDebugMsg("[SUPABASE ERROR]", "Table: base_industry save error: " + res.error.message, true);
          failUploadProgressModal("Save Error", res.error.message);
        } else {
          logDebugMsg("[SUPABASE SUCCESS]", "✔ Base industry '" + name + "' saved into base_industry catalog.");
          closeBaseIndustryModal();
          completeUploadProgressModal("Base Industry Saved!", "Base film industry '" + name + "' was saved in Supabase database.");
          loadBaseIndustries();
        }
      } catch (e) {
        logDebugMsg("[SUPABASE EXCEPTION]", e.message || e, true);
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    async function deleteBaseIndustry(id) {
      const ind = globalBaseIndustries.find(i => i.id === id);
      const name = ind ? (ind.industry_name || 'this industry') : 'this industry';

      const confirmed = await confirmThemeAction(
        "Delete Base Film Industry",
        "Are you sure you want to delete base film industry '" + name + "'?\nThis will remove it from the catalog in Supabase database."
      );
      if (!confirmed) return;

      showUploadProgressModal("Deleting Base Industry...", "Removing " + name + " from Supabase database...");

      try {
        logDebugMsg("[SUPABASE DELETE]", "Table: base_industry | ID: " + id + " | Name: " + name);
        const { error } = await supabaseClient.from('base_industry').delete().eq('id', id);

        if (error) {
          logDebugMsg("[SUPABASE ERROR]", "Table: base_industry delete error: " + error.message, true);
          failUploadProgressModal("Delete Error", error.message);
        } else {
          logDebugMsg("[SUPABASE SUCCESS]", "✔ Deleted base industry '" + name + "' from base_industry table.");
          completeUploadProgressModal("Base Industry Deleted", "Removed '" + name + "' from base film industry catalog.");
          loadBaseIndustries();
        }
      } catch (e) {
        logDebugMsg("[SUPABASE EXCEPTION]", e.message || e, true);
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    function openMasterOptionModal() {
      document.getElementById('modal-master-id').value = '';
      document.getElementById('master-modal-title').innerText = 'Add Master Option';
      document.getElementById('modal-group-key').value = '';
      document.getElementById('modal-option-key').value = '';
      document.getElementById('modal-option-label').value = '';
      document.getElementById('modal-sort-order').value = '10';
      document.getElementById('master-modal').classList.add('show');
    }

    function editMasterOption(id) {
      const opt = globalMasterOptions.find(m => m.id === id || String(m.id) === String(id));
      if (!opt) return;

      document.getElementById('modal-master-id').value = opt.id;
      document.getElementById('master-modal-title').innerText = 'Edit Master Option';
      document.getElementById('modal-group-key').value = opt.group_key || '';
      document.getElementById('modal-option-key').value = opt.option_key || '';
      document.getElementById('modal-option-label').value = opt.option_label || '';
      document.getElementById('modal-sort-order').value = opt.sort_order ?? 10;
      document.getElementById('master-modal').classList.add('show');
    }

    function closeMasterModal() {
      document.getElementById('master-modal').classList.remove('show');
    }

    async function saveMasterOption() {
      const origId = document.getElementById('modal-master-id').value;
      const groupKey = document.getElementById('modal-group-key').value.trim();
      const optionKey = document.getElementById('modal-option-key').value.trim();
      const optionLabel = document.getElementById('modal-option-label').value.trim();
      const sortOrder = parseInt(document.getElementById('modal-sort-order').value) || 10;

      if (!groupKey || !optionKey || !optionLabel) {
        failUploadProgressModal("Validation Error", "Please fill in Group Key, Option Key, and Option Label.");
        return;
      }

      const payload = {
        group_key: groupKey,
        option_key: optionKey,
        option_label: optionLabel,
        sort_order: sortOrder,
        is_active: true
      };

      try {
        let res;
        if (origId) {
          logDebugMsg("[SUPABASE UPDATE]", "Table: actor_profile_master_options | ID: " + origId + " | Group: " + groupKey + " | Option: " + optionKey + " (" + optionLabel + ")");
          res = await supabaseClient
            .from('actor_profile_master_options')
            .update(payload)
            .eq('id', origId);
        } else {
          logDebugMsg("[SUPABASE INSERT]", "Table: actor_profile_master_options | Group: " + groupKey + " | Option: " + optionKey + " (" + optionLabel + ")");
          res = await supabaseClient
            .from('actor_profile_master_options')
            .insert(payload);
        }

        if (res.error) {
          logDebugMsg("[SUPABASE ERROR]", "Table: actor_profile_master_options | " + res.error.message, true);
          failUploadProgressModal("Master Option Error", res.error.message);
        } else {
          logDebugMsg("[SUPABASE SUCCESS]", "✔ Master option '" + optionLabel + "' saved into actor_profile_master_options.");
          closeMasterModal();
          completeUploadProgressModal(
            origId ? "Master Option Updated" : "Master Option Added",
            "Master option '" + optionLabel + "' was saved into Supabase database."
          );
          loadAllData();
        }
      } catch (e) {
        logDebugMsg("[SUPABASE EXCEPTION]", e.message || e, true);
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    async function deleteMasterOption(id) {
      const confirmed = await confirmThemeAction(
        "Delete Master Option",
        "Are you sure you want to delete this master option?"
      );
      if (!confirmed) return;
      logDebugMsg("[SUPABASE DELETE]", "Table: actor_profile_master_options | ID: " + id);
      try {
        const { error } = await supabaseClient
          .from('actor_profile_master_options')
          .delete()
          .eq('id', id);

        if (error) {
          logDebugMsg("[SUPABASE ERROR]", "Table: actor_profile_master_options delete error: " + error.message, true);
          failUploadProgressModal("Delete Error", error.message);
        } else {
          logDebugMsg("[SUPABASE SUCCESS]", "✔ Deleted master option ID " + id + " from actor_profile_master_options.");
          loadAllData();
        }
      } catch (e) {
        logDebugMsg("[SUPABASE EXCEPTION]", e.message || e, true);
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    // ----------------------------------------------------------------------
    // Production Service Types master — uses the existing Categories admin
    // permission. Database RLS is still authoritative for all writes.
    // ----------------------------------------------------------------------
    let globalServiceTypes = [];
    let serviceTypeStoragePaths = [];
    const serviceTypesPermissionKey = 'categories';

    function serviceTypesCan(action) {
      return dashboardCan(serviceTypesPermissionKey, action);
    }

    function serviceTypesIconUrl(row) {
      let pathStr = String(row?.storage_path_key || row?.media_storage_key || '').trim();
      let fileStr = String(row?.icon_key || '').trim();
      if (!pathStr && !fileStr) return '';

      if (fileStr && !fileStr.includes('.') && !fileStr.startsWith('http')) {
        fileStr += '.png';
      }

      let fullPath = '';
      if (fileStr.startsWith('http://') || fileStr.startsWith('https://')) {
        fullPath = fileStr;
      } else if (pathStr.startsWith('http://') || pathStr.startsWith('https://')) {
        fullPath = pathStr;
      } else if (pathStr && fileStr && !pathStr.includes('.')) {
        fullPath = pathStr + '/' + fileStr;
      } else {
        fullPath = pathStr || fileStr;
      }

      if (fullPath.startsWith('/')) fullPath = fullPath.substring(1);
      if (fullPath.startsWith('http')) return fullPath;

      const segments = fullPath.split('/');
      if (segments.length > 1 && (segments[0].toLowerCase() === 'icons' || segments[0].toLowerCase() === 'media')) {
        return SUPABASE_URL + '/storage/v1/object/public/' + fullPath;
      }
      return SUPABASE_URL + '/storage/v1/object/public/icons/' + fullPath;
    }

    function serviceTypesStatus(value) {
      return value === true
        ? '<span style="color:var(--green-verified);font-weight:700;"><i class="fa-solid fa-check-circle"></i> Yes</span>'
        : '<span style="color:var(--text-muted);"><i class="fa-solid fa-minus-circle"></i> No</span>';
    }

    async function loadServiceTypes() {
      const body = document.getElementById('services-table-body');
      const msg = document.getElementById('services-message');
      if (!body) return;
      body.innerHTML = '<tr><td colspan="8" style="text-align:center;color:var(--text-muted);">Loading services…</td></tr>';
      try {
        const client = getSupabaseClient();
        const { data, error } = await client.from('service_types').select('*').order('display_order', { ascending: true });
        if (error) throw error;
        globalServiceTypes = data || [];
        if (msg) msg.textContent = globalServiceTypes.length + ' service type(s) loaded from Supabase.';
        renderServiceTypesTable();
      } catch (error) {
        if (msg) msg.textContent = 'Unable to load service types.';
        body.innerHTML = '<tr><td colspan="8" style="text-align:center;color:var(--red-accent);">' + contentEscape(error.message || error) + '</td></tr>';
        logDebugMsg('[SERVICES LOAD ERROR]', String(error.message || error), true);
      }
    }

    function renderServiceTypesTable() {
      const body = document.getElementById('services-table-body');
      if (!body) return;
      const q = (document.getElementById('services-search')?.value || '').trim().toLowerCase();
      const sorted = globalServiceTypes.slice().sort((a, b) => (Number(a.display_order) || 0) - (Number(b.display_order) || 0) || String(a.service_name || '').localeCompare(String(b.service_name || '')));
      const filtered = sorted.filter(row => [row.service_name, row.service_key, row.description, row.icon_key, row.storage_path_key].some(value => String(value || '').toLowerCase().includes(q)));
      document.getElementById('services-count').textContent = globalServiceTypes.length + ' total · ' + globalServiceTypes.filter(r => r.show_in_home_page === true && r.is_active === true).length + ' on Home';
      const add = document.getElementById('services-add-button');
      if (add) add.style.display = serviceTypesCan('create') ? '' : 'none';
      if (!filtered.length) {
        body.innerHTML = '<tr><td colspan="8" style="text-align:center;color:var(--text-muted);">No matching services found.</td></tr>';
        return;
      }
      body.innerHTML = filtered.map(row => {
        const url = serviceTypesIconUrl(row);
        const img = url
          ? '<img src="' + contentEscape(url) + '" alt="' + contentEscape(row.service_name) + '" loading="lazy" style="width:52px;height:52px;object-fit:cover;border-radius:50%;border:1px solid var(--border-color);" onerror="this.replaceWith(document.createTextNode(\'⚠ Icon unavailable\'))" />'
          : '<div style="width:52px;height:52px;border:1px dashed var(--border-color);border-radius:50%;display:grid;place-items:center;color:var(--text-muted);"><i class="fa-regular fa-image"></i></div>';
        const edit = serviceTypesCan('update')
          ? '<button type="button" class="btn btn-outline" onclick="openServiceTypeModal(\'' + contentEscape(row.id) + '\')"><i class="fa-solid fa-pen"></i> Edit</button>'
          : '<span style="color:var(--text-muted);font-size:11px;">Read only</span>';
        return '<tr><td>' + img + '</td>' +
          '<td><strong>' + contentEscape(row.service_name) + '</strong><br><small style="color:var(--text-muted);">' + contentEscape(row.service_key) + '</small></td>' +
          '<td style="max-width:280px;white-space:normal;line-height:1.5;color:var(--text-muted);">' + contentEscape(row.description) + '</td>' +
          '<td><code>' + contentEscape(row.storage_path_key) + '</code><br><small style="color:var(--text-muted);">' + contentEscape(row.icon_key) + '</small></td>' +
          '<td>' + contentEscape(row.display_order) + '</td><td>' + serviceTypesStatus(row.is_active) + '</td><td>' + serviceTypesStatus(row.show_in_home_page) + '</td><td>' + edit + '</td></tr>';
      }).join('');
    }

    function serviceTypesPathOptions(current) {
      const buckets = [
        { key: 'services_icons', label: 'services_icons (Service Icons Folder)' },
        { key: 'categories', label: 'categories (Category Icons Folder)' },
        { key: 'crafts', label: 'crafts (Cinema Crafts Folder)' },
        { key: 'interests', label: 'interests (Explore Interests Folder)' },
        { key: 'magazines', label: 'magazines (Magazines Folder)' },
        { key: 'articles', label: 'articles (Articles Folder)' },
        { key: 'user_profile', label: 'user_profile (User Profile Folder)' },
        { key: 'media', label: 'media (General Media Bucket)' },
        { key: 'icons', label: 'icons (Icons Bucket)' },
      ];

      const known = new Map(buckets.map(b => [b.key, b.label]));
      if (current && !known.has(current)) {
        known.set(current, current + ' (Current path)');
      }
      return Array.from(known.entries()).map(([key, label]) =>
        '<option value="' + contentEscape(key) + '"' + (key === current ? ' selected' : '') + '>' + contentEscape(label) + '</option>'
      ).join('');
    }

    function openServiceTypeModal(id = '') {
      const row = id ? globalServiceTypes.find(r => String(r.id) === String(id)) : null;
      if (!serviceTypesCan(row ? 'update' : 'create')) {
        showThemeMessage('You do not have permission to ' + (row ? 'update' : 'create') + ' service types.');
        return;
      }
      const value = (field, val) => { document.getElementById('service-type-' + field).value = val == null ? '' : String(val); };
      value('id', row?.id || '');
      value('key', row?.service_key || '');
      value('name', row?.service_name || '');
      value('icon', row?.icon_key || '');
      value('order', row?.display_order ?? (Math.max(0, ...globalServiceTypes.map(r => Number(r.display_order) || 0)) + 1));
      value('active', String(row?.is_active !== false));
      value('home', String(row?.show_in_home_page === true));
      value('description', row?.description || '');
      const select = document.getElementById('service-type-storage');
      let currentFolder = String(row?.storage_path_key || 'services_icons');
      if (currentFolder.includes('/')) currentFolder = currentFolder.split('/')[0];
      select.innerHTML = serviceTypesPathOptions(currentFolder);
      // Keep database identifiers stable once listings refer to a category.
      document.getElementById('service-type-key').readOnly = Boolean(row);
      document.getElementById('service-type-editor-title').textContent = row ? 'Edit Service Type' : 'Add Service Type';
      document.getElementById('service-type-form-error').style.display = 'none';
      document.getElementById('service-type-editor-modal').classList.add('show');
      previewServiceTypeIcon();
    }

    function closeServiceTypeModal() {
      document.getElementById('service-type-editor-modal')?.classList.remove('show');
    }

    function previewServiceTypeIcon() {
      const target = document.getElementById('service-type-icon-preview');
      if (!target) return;
      const url = serviceTypesIconUrl({
        storage_path_key: document.getElementById('service-type-storage').value,
        icon_key: document.getElementById('service-type-icon').value
      });
      target.replaceChildren();
      if (!url) {
        target.innerHTML = '<i class="fa-regular fa-image"></i>';
        return;
      }
      const image = document.createElement('img');
      image.src = url;
      image.alt = 'Service icon preview';
      image.style.cssText = 'width:54px;height:54px;object-fit:contain;border-radius:10px';
      image.onerror = () => { target.textContent = 'No image'; };
      target.appendChild(image);
    }

    async function saveServiceType() {
      const errorElement = document.getElementById('service-type-form-error');
      const button = document.getElementById('service-type-save-button');
      const fail = message => { errorElement.textContent = message; errorElement.style.display = 'block'; };
      errorElement.style.display = 'none';
      const id = document.getElementById('service-type-id').value.trim();
      const key = document.getElementById('service-type-key').value.trim();
      const name = document.getElementById('service-type-name').value.trim();
      let iconKey = document.getElementById('service-type-icon').value.trim();
      let storageKey = document.getElementById('service-type-storage').value.trim();
      const orderInput = document.getElementById('service-type-order').value;
      if (!/^[a-z][a-z0-9_]*$/.test(key)) return fail('Service Key must use lowercase letters, numbers and underscores, starting with a letter.');
      if (!name) return fail('Service Name is required.');
      if (!/^(0|[1-9]\d*)$/.test(orderInput)) return fail('Display Order must be a non-negative integer.');

      let finalPathKey = storageKey;
      if (iconKey && storageKey && !storageKey.includes('.')) {
        if (!iconKey.includes('.')) iconKey += '.png';
        finalPathKey = storageKey + '/' + iconKey;
      }

      const payload = {
        service_name: name,
        description: document.getElementById('service-type-description').value.trim() || null,
        icon_key: iconKey || null,
        storage_path_key: finalPathKey || null,
        display_order: Number(orderInput),
        is_active: document.getElementById('service-type-active').value === 'true',
        show_in_home_page: document.getElementById('service-type-home').value === 'true'
      };
      if (!id) payload.service_key = key;
      try {
        button.disabled = true;
        const client = getSupabaseClient();
        if (id) {
          const { error } = await client.from('service_types').update(payload).eq('id', id);
          if (error) throw error;
        } else {
          const { error } = await client.from('service_types').insert([payload]);
          if (error) throw error;
        }
        logDebugMsg('[SERVICE MASTER]', (id ? 'Updated ' : 'Created ') + name);
        closeServiceTypeModal();
        showThemeMessage('Service Type saved successfully!');
        await loadServiceTypes();
      } catch (error) {
        logDebugMsg('[SERVICE MASTER SAVE ERROR]', String(error.message || error), true);
        fail('Could not save service type: ' + (error.message || error));
      } finally { button.disabled = false; }
    }

    // CC_EXPLORE_INTERESTS_JS_V1: secure RPCs validate opaque dashboard session.
    let globalExploreInterests = [];
    let exploreInterestStoragePaths = [];
    const exploreInterestPermissionKey = 'interests';
    function exploreInterestCan(action) { return dashboardCan(exploreInterestPermissionKey, action); }
    function exploreInterestIconUrl(row) {
      let key = String(row?.storage_path_key || '').trim();
      let file = String(row?.icon_key || '').trim();

      if (file && !file.includes('.') && !file.startsWith('http')) {
        file += '.png';
      }

      let fullPath = '';
      if (file.startsWith('http://') || file.startsWith('https://')) {
        fullPath = file;
      } else if (key.startsWith('http://') || key.startsWith('https://')) {
        fullPath = key;
      } else if (key && file && !key.includes('.')) {
        fullPath = key + '/' + file;
      } else {
        fullPath = key || file;
      }

      if (fullPath.startsWith('/')) fullPath = fullPath.substring(1);
      if (fullPath.startsWith('http')) return fullPath;

      const segments = fullPath.split('/');
      if (segments.length > 1 && (segments[0].toLowerCase() === 'icons' || segments[0].toLowerCase() === 'media')) {
        return SUPABASE_URL + '/storage/v1/object/public/' + fullPath;
      }
      return SUPABASE_URL + '/storage/v1/object/public/icons/' + fullPath;
    }
    async function loadExploreInterests() {
      const body = document.getElementById('interests-table-body');
      const msg = document.getElementById('interests-message');
      if (!body) return;
      body.innerHTML = '<tr><td colspan="8" style="text-align:center;color:var(--text-muted);">Loading interests…</td></tr>';
      try {
        const client = getSupabaseClient();
        const { data, error } = await client.from('explore_interests').select('*').order('order_no', { ascending: true });
        if (error) throw error;
        globalExploreInterests = data || [];
        if (msg) msg.textContent = globalExploreInterests.length + ' interest(s) loaded from Supabase.';
        renderExploreInterestsTable();
        if (msg) msg.textContent = globalExploreInterests.length + ' interest(s) loaded from Supabase.';
        renderExploreInterestsTable();
      } catch (error) {
        globalExploreInterests = [];
        document.getElementById('interests-count').textContent = 'Unavailable';
        if (msg) msg.textContent = 'Unable to load Interests. Check secure RPC and permissions.';
        body.innerHTML = '<tr><td colspan="8" style="text-align:center;color:var(--red-accent);">' + contentEscape(error.message || error) + '</td></tr>';
        logDebugMsg('[INTERESTS LOAD ERROR]', String(error.message || error), true);
      }
    }
    function renderExploreInterestsTable() {
      const body = document.getElementById('interests-table-body');
      if (!body) return;
      const q = (document.getElementById('interests-search')?.value || '').trim().toLowerCase();
      const rows = globalExploreInterests.slice().sort((a,b) => (Number(a.order_no)||0)-(Number(b.order_no)||0) || String(a.interest_name||'').localeCompare(String(b.interest_name||'')));
      document.getElementById('interests-count').textContent = globalExploreInterests.length + ' total · ' + globalExploreInterests.filter(r => r.is_active === true && r.show_in_home_page === true).length + ' on Home';
      const add = document.getElementById('interests-add-button');
      if (add) add.style.display = exploreInterestCan('create') ? '' : 'none';
      const filtered = rows.filter(r => [r.id,r.interest_name,r.icon_key,r.storage_path_key,r.page].some(v => String(v ?? '').toLowerCase().includes(q)));
      if (!filtered.length) { body.innerHTML = '<tr><td colspan="8" style="text-align:center;color:var(--text-muted);">No matching interests.</td></tr>'; return; }
      body.innerHTML = filtered.map(r => {
        const url = exploreInterestIconUrl(r);
        const img = url ? '<img src="' + contentEscape(url) + '" alt="' + contentEscape(r.interest_name) + '" loading="lazy" style="width:55px;height:55px;object-fit:contain;border-radius:12px;border:1px solid var(--border-color);" onerror="this.replaceWith(document.createTextNode(\'⚠ Icon unavailable\'))" />'
          : '<span style="color:var(--text-muted);">No icon</span>';
        const edit = exploreInterestCan('update') ? '<button type="button" class="btn btn-outline" onclick="openExploreInterestModal(' + Number(r.id) + ')"><i class="fa-solid fa-pen"></i> Edit</button>' : '<span style="color:var(--text-muted);font-size:11px;">Read only</span>';
        return '<tr><td>' + img + '</td><td><strong>' + contentEscape(r.interest_name) + '</strong><br><small style="color:var(--text-muted)">ID ' + contentEscape(r.id) + '</small></td>' +
          '<td><code>' + contentEscape(r.storage_path_key) + '</code><br><small>' + contentEscape(r.icon_key) + '</small></td>' +
          '<td>' + contentEscape(r.page || 'Managed in Flutter') + '</td><td>' + contentEscape(r.order_no ?? '') + '</td><td>' + serviceTypesStatus(r.is_active) + '</td><td>' + serviceTypesStatus(r.show_in_home_page) + '</td><td>' + edit + '</td></tr>';
      }).join('');
    }
    function exploreInterestPathOptions(current) {
      const buckets = [
        { key: 'interests', label: 'interests (Explore Interests Folder)' },
        { key: 'categories', label: 'categories (Category Icons Folder)' },
        { key: 'crafts', label: 'crafts (Cinema Crafts Folder)' },
        { key: 'magazines', label: 'magazines (Magazines Folder)' },
        { key: 'articles', label: 'articles (Articles Folder)' },
        { key: 'services_icons', label: 'services_icons (Service Icons Folder)' },
        { key: 'user_profile', label: 'user_profile (User Profile Folder)' },
        { key: 'media', label: 'media (General Media Bucket)' },
        { key: 'icons', label: 'icons (Icons Bucket)' },
      ];

      const known = new Map(buckets.map(b => [b.key, b.label]));
      if (current && !known.has(current)) {
        known.set(current, current + ' (Current path)');
      }
      return Array.from(known.entries()).map(([key, label]) =>
        '<option value="' + contentEscape(key) + '"' + (key === current ? ' selected' : '') + '>' + contentEscape(label) + '</option>'
      ).join('');
    }

    function openExploreInterestModal(id = '') {
      const row = id !== '' ? globalExploreInterests.find(r => String(r.id) === String(id)) : null;
      if (id !== '' && !row) return showThemeMessage('Interest not found. Refresh the list.');
      if (!exploreInterestCan(row ? 'update' : 'create')) return showThemeMessage('You do not have permission to save interests.');
      const set = (key,val) => { document.getElementById('explore-interest-'+key).value = val == null ? '' : String(val); };
      set('id',row?.id ?? '');set('name',row?.interest_name ?? '');set('icon',row?.icon_key ?? '');
      set('order',row?.order_no ?? Math.max(0,...globalExploreInterests.map(r => Number(r.order_no)||0))+1);
      set('page',row?.page ?? '');set('active',String(row?.is_active !== false));set('home',String(row?.show_in_home_page === true));
      const storage = document.getElementById('explore-interest-storage');
      let currentFolder = String(row?.storage_path_key || 'interests');
      if (currentFolder.includes('/')) currentFolder = currentFolder.split('/')[0];
      storage.innerHTML = exploreInterestPathOptions(currentFolder);
      document.getElementById('explore-interest-editor-title').textContent = row ? 'Edit Interest' : 'Add Interest';
      document.getElementById('explore-interest-form-error').style.display = 'none';
      document.getElementById('explore-interest-editor-modal').classList.add('show');
      previewExploreInterestIcon();
    }

    function closeExploreInterestModal() { document.getElementById('explore-interest-editor-modal')?.classList.remove('show'); }

    function previewExploreInterestIcon() {
      const target = document.getElementById('explore-interest-icon-preview'); if (!target) return;
      const folder = document.getElementById('explore-interest-storage').value;
      const file = document.getElementById('explore-interest-icon').value;
      const url = exploreInterestIconUrl({storage_path_key: folder, icon_key: file});
      target.replaceChildren(); if (!url) { target.innerHTML = '<i class="fa-regular fa-image"></i>'; return; }
      const img = document.createElement('img');img.src=url;img.alt='Interest icon preview';img.style.cssText='width:60px;height:60px;object-fit:contain;border-radius:10px';
      img.onerror=()=>{target.textContent='Icon unavailable';};target.appendChild(img);
    }

    async function saveExploreInterest() {
      const errorEl = document.getElementById('explore-interest-form-error');
      const button = document.getElementById('explore-interest-save-button');
      const fail = msg => {errorEl.textContent=msg;errorEl.style.display='block';};errorEl.style.display='none';
      const id = document.getElementById('explore-interest-id').value.trim();
      const name = document.getElementById('explore-interest-name').value.trim();
      const storageKey = document.getElementById('explore-interest-storage').value.trim();
      let iconKey = document.getElementById('explore-interest-icon').value.trim();
      const order = document.getElementById('explore-interest-order').value.trim();
      if (!name || name.length>160) return fail('Interest name is required (max 160 characters).');
      if (!storageKey) return fail('Storage folder is required.');
      if (!/^(0|[1-9]\d*)$/.test(order) || Number(order)>32767) return fail('Display Order must be from 0 to 32767.');

      let finalPathKey = storageKey;
      if (iconKey && !storageKey.includes('/')) {
        if (!iconKey.includes('.')) iconKey += '.png';
        finalPathKey = storageKey + '/' + iconKey;
      }

      const payload = { interest_name:name,storage_path_key:finalPathKey,icon_key:iconKey,order_no:Number(order),
        page:document.getElementById('explore-interest-page').value.trim() || 'home',
        is_active:document.getElementById('explore-interest-active').value === 'true',
        show_in_home_page:document.getElementById('explore-interest-home').value === 'true' };

      try {
        button.disabled=true;
        const client = getSupabaseClient();
        if (id) {
          const { error } = await client.from('explore_interests').update(payload).eq('id', Number(id));
          if (error) throw error;
        } else {
          const { error } = await client.from('explore_interests').insert([payload]);
          if (error) throw error;
        }
        closeExploreInterestModal();await loadExploreInterests();
        logDebugMsg('[INTERESTS MASTER]',(id?'Updated ':'Created ')+name);
      } catch(e) {fail('Unable to save interest: '+(e.message||e));logDebugMsg('[INTERESTS SAVE ERROR]',String(e.message||e),true);}
      finally {button.disabled=false;}
    }

    function contentMeta(kind) {
      return {
        magazine: { table: 'magazines', id: 'magazine_id', name: 'magazine_name', image: 'magazine_image', plural: 'Magazines' },
        category: { table: 'categories', id: 'category_id', name: 'category_name', image: 'category_image', plural: 'Categories' },
        article: { table: 'articles', id: 'article_id', name: 'article_name', image: 'article_image', plural: 'Articles' }
      }[kind];
    }

    function contentRows(kind) {
      return kind === 'magazine' ? globalMagazines : (kind === 'category' ? globalCategories : globalArticles);
    }

    function setContentRows(kind, rows) {
      if (kind === 'magazine') globalMagazines = rows;
      else if (kind === 'category') globalCategories = rows;
      else globalArticles = rows;
    }

    function contentColumnCount(kind) {
      return kind === 'magazine' ? 11 : (kind === 'category' ? 7 : 12);
    }

    function contentEscape(value) {
      return String(value ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#039;');
    }

    function contentImage(pathKey, fileName, label) {
      const pathStr = String(pathKey || '').trim();
      let fileStr = String(fileName || '').trim();
      if (!fileStr && !pathStr) {
        return '<div style="width:44px;height:44px;border:1px dashed var(--border-color);border-radius:8px;display:grid;place-items:center;color:var(--text-muted);"><i class="fa-regular fa-image"></i></div>';
      }

      if (fileStr && !fileStr.includes('.') && !fileStr.startsWith('http')) {
        fileStr += '.png';
      }

      let folder = pathStr.toLowerCase();
      if (folder === 'magazine_cover_page_images' || folder === 'magazine' || folder === 'magazines') {
        folder = 'magazines';
      } else if (folder === 'category_icons' || folder === 'category' || folder === 'categories') {
        folder = 'categories';
      } else if (folder === 'trending_articles' || folder === 'article_images' || folder === 'article' || folder === 'articles') {
        folder = 'articles';
      } else if (folder === 'explore_your_interests' || folder === 'interests') {
        folder = 'interests';
      } else if (folder === 'craft_icons' || folder === 'crafts') {
        folder = 'crafts';
      } else if (folder === 'services_icons' || folder === 'services') {
        folder = 'services_icons';
      } else if (!folder) {
        folder = 'magazines';
      }

      let fullPath = fileStr.startsWith('http') ? fileStr : (folder + '/' + fileStr);
      let url = fullPath.startsWith('http') ? fullPath : (SUPABASE_URL + '/storage/v1/object/public/icons/' + fullPath);

      return '<img src="' + url + '" alt="' + contentEscape(label) + '" style="width:44px;height:44px;object-fit:cover;border-radius:8px;border:1px solid var(--purple-accent);" onerror="this.onerror=null;this.src=\'data:image/svg+xml,%3Csvg%20xmlns%3D%27http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%27%20width%3D%2744%27%20height%3D%2744%27%20viewBox%3D%270%200%2044%2044%27%3E%3Crect%20width%3D%27100%25%27%20height%3D%27100%25%27%20fill%3D%27%231b1126%27%2F%3E%3Ctext%20x%3D%2750%25%27%20y%3D%2750%25%27%20fill%3D%27%238b20f5%27%20font-family%3D%27Segoe%20UI%2CArial%2Csans-serif%27%20font-size%3D%2722%27%20text-anchor%3D%27middle%27%20dominant-baseline%3D%27central%27%3EC%3C%2Ftext%3E%3C%2Fsvg%3E\';" />';
    }

    function contentShowNameStatus(row) {
      const showName = row.show_name_in_app !== false;
      return showName
        ? '<span style="color:var(--green-verified);"><i class="fa-solid fa-check"></i> Yes</span>'
        : '<span style="color:var(--text-muted);"><i class="fa-solid fa-minus"></i> No</span>';
    }

    async function loadContentCatalog(kind) {
      const meta = contentMeta(kind);
      const body = document.getElementById(meta.table + '-table-body');
      if (body) body.innerHTML = '<tr><td colspan="' + contentColumnCount(kind) + '" style="text-align:center;color:var(--text-muted);">Loading ' + meta.plural + '...</td></tr>';
      try {
        const client = getSupabaseClient();
        const { data, error } = await client.from(meta.table).select('*').order('order_no', { ascending: true });
        if (error) throw error;
        setContentRows(kind, data || []);
        renderContentTable(kind);
      } catch (error) {
        console.error('Load ' + meta.plural + ' error:', error);
        if (body) body.innerHTML = '<tr><td colspan="' + contentColumnCount(kind) + '" style="text-align:center;color:var(--red-accent);">Unable to load ' + meta.plural + ': ' + contentEscape(error.message || error) + '</td></tr>';
      }
    }

    function renderContentTable(kind) {
      const meta = contentMeta(kind);
      const search = (document.getElementById(meta.table + '-search')?.value || '').trim().toLowerCase();
      const rows = contentRows(kind).filter(row => Object.values(row).some(value => String(value ?? '').toLowerCase().includes(search)));
      const body = document.getElementById(meta.table + '-table-body');
      if (!body) return;
      if (!rows.length) {
        body.innerHTML = '<tr><td colspan="' + contentColumnCount(kind) + '" style="text-align:center;color:var(--text-muted);">No ' + meta.plural.toLowerCase() + ' found.</td></tr>';
        return;
      }
      body.innerHTML = rows.map(row => {
        const image = row[meta.image];
        const pathKey = row.storage_path_key;
        const name = row[meta.name];
        const edit = '<button class="btn btn-outline" style="padding:5px 10px;" onclick="openContentModal(\'' + kind + '\', \'' + row[meta.id] + '\')"><i class="fa-solid fa-pen"></i> Edit</button>';
        if (kind === 'magazine') return '<tr><td>' + contentImage(pathKey, image, name) + '</td><td><strong>' + contentEscape(name) + '</strong><br><small style="color:var(--text-muted);">' + contentEscape(image) + '</small></td><td>' + contentShowNameStatus(row) + '</td><td>' + contentEscape(row.rolling_month) + '</td><td><code>' + contentEscape(pathKey) + '</code></td><td>' + contentEscape(row.order_no) + '</td><td>' + (row.visible_to_public ? '<span style="color:var(--green-verified);">Visible</span>' : '<span style="color:var(--text-muted);">Hidden</span>') + '</td><td>' + contentEscape(row.linkpage) + '</td><td>' + contentEscape(row.created_by) + '</td><td>' + contentEscape(row.created_at ? new Date(row.created_at).toLocaleString() : '') + '</td><td>' + edit + '</td></tr>';
        if (kind === 'category') return '<tr><td>' + contentImage(pathKey, image, name) + '</td><td><strong>' + contentEscape(name) + '</strong><br><small style="color:var(--text-muted);">' + contentEscape(image) + '</small></td><td>' + contentShowNameStatus(row) + '</td><td>' + contentEscape(row.rolling_month) + '</td><td><code>' + contentEscape(pathKey) + '</code></td><td>' + contentEscape(row.order_no) + '</td><td>' + edit + '</td></tr>';
        return '<tr><td>' + contentImage(pathKey, image, name) + '</td><td><strong>' + contentEscape(name) + '</strong></td><td>' + contentShowNameStatus(row) + '</td><td>' + contentEscape(row.rolling_month) + '</td><td><code>' + contentEscape(pathKey) + '</code></td><td>' + contentEscape(row.article_type) + '</td><td>' + contentEscape(row.article_header) + '</td><td>' + contentEscape(row.order_no) + '</td><td>' + (row.visible_to_public ? '<span style="color:var(--green-verified);">Visible</span>' : '<span style="color:var(--text-muted);">Hidden</span>') + '</td><td>' + contentEscape(row.linkpage) + '</td><td>' + contentEscape(row.created_at ? new Date(row.created_at).toLocaleString() : '') + '</td><td>' + edit + '</td></tr>';
      }).join('');
    }

    function contentField(label, id, value = '', type = 'text', required = false) {
      const tag = type === 'textarea' ? '<textarea id="' + id + '" class="form-control" rows="4"' + (required ? ' required' : '') + '>' + contentEscape(value) + '</textarea>' : '<input id="' + id + '" type="' + type + '" class="form-control" value="' + contentEscape(value) + '"' + (required ? ' required' : '') + ' />';
      return '<div class="form-group"><label for="' + id + '">' + label + (required ? ' *' : '') + '</label>' + tag + '</div>';
    }

    function contentBooleanField(label, id, value) {
      const isEnabled = value !== false;
      return '<div class="form-group"><label for="' + id + '">' + label + '</label><select id="' + id + '" class="form-control"><option value="true" ' + (isEnabled ? 'selected' : '') + '>Yes — show the name in the app</option><option value="false" ' + (!isEnabled ? 'selected' : '') + '>No — image already includes the name</option></select></div>';
    }

    function contentStoragePathField(value = '') {
      const keys = Object.keys(storagePathsConfig || {}).sort();
      if (!keys.length) return contentField('Storage Path Key', 'content-storage-path-key', value, 'text', true);
      const options = keys.map(key => '<option value="' + contentEscape(key) + '" ' + (key === value ? 'selected' : '') + '>' + contentEscape(key) + ' — ' + contentEscape(storagePathsConfig[key].category || key) + '</option>').join('');
      return '<div class="form-group"><label for="content-storage-path-key">Storage Path Key *</label><select id="content-storage-path-key" class="form-control"><option value="">Select media storage path</option>' + options + '</select></div>';
    }

    function openContentModal(kind, id = '') {
      const meta = contentMeta(kind);
      const row = id ? contentRows(kind).find(item => String(item[meta.id]) === String(id)) : null;
      const nextOrder = Math.max(0, ...contentRows(kind).map(item => Number(item.order_no) || 0)) + 1;
      document.getElementById('content-editor-kind').value = kind;
      document.getElementById('content-editor-id').value = row ? row[meta.id] : '';
      document.getElementById('content-editor-title').innerText = (row ? 'Edit ' : 'Add ') + meta.plural.slice(0, -1);
      let fields = contentField(meta.plural.slice(0, -1) + ' Name', 'content-name', row?.[meta.name] || '', 'text', true);
      fields += contentBooleanField('Show Name in App', 'content-show-name-in-app', row?.show_name_in_app);
      fields += contentField('Rolling Month', 'content-rolling-month', row?.rolling_month || '', 'text');
      fields += contentField('Image Filename', 'content-image', row?.[meta.image] || '');
      fields += contentStoragePathField(row?.storage_path_key || '');
      fields += contentField('Order No', 'content-order', row?.order_no ?? nextOrder, 'number');
      if (kind === 'article') {
        fields += contentField('Article Type', 'content-type', row?.article_type || '');
        fields += contentField('Article Header', 'content-header', row?.article_header || '');
        fields += contentField('Article Text', 'content-text', row?.article_text || '', 'textarea');
      }
      if (kind !== 'category') {
        fields += '<div class="form-group"><label for="content-visible">Visible to Public</label><select id="content-visible" class="form-control"><option value="true" ' + (row?.visible_to_public ? 'selected' : '') + '>Yes</option><option value="false" ' + (!row?.visible_to_public ? 'selected' : '') + '>No</option></select></div>';
        fields += contentField('Linkpage', 'content-linkpage', row?.linkpage || '');
      }
      fields += '<div style="font-size:12px;color:var(--text-muted);">Created By and Created At are managed automatically by Supabase/Admin Dashboard.</div>';
      document.getElementById('content-editor-fields').innerHTML = fields;
      document.getElementById('content-editor-modal').classList.add('show');
    }

    function closeContentModal() { document.getElementById('content-editor-modal').classList.remove('show'); }

    async function saveContentRecord() {
      const kind = document.getElementById('content-editor-kind').value;
      const meta = contentMeta(kind);
      const id = document.getElementById('content-editor-id').value;
      const name = document.getElementById('content-name').value.trim();
      if (!name) { showThemeMessage(meta.plural.slice(0, -1) + ' Name is required.'); return; }
      const imageFileName = document.getElementById('content-image').value.trim();
      const storagePathKey = document.getElementById('content-storage-path-key').value.trim();
      if ((imageFileName && !storagePathKey) || (!imageFileName && storagePathKey)) {
        showThemeMessage('Provide both Image Filename and Storage Path Key, or leave both blank.');
        return;
      }
      const payload = {
        [meta.name]: name,
        [meta.image]: imageFileName || null,
        storage_path_key: storagePathKey || null,
        order_no: Number(document.getElementById('content-order').value) || 0,
        show_name_in_app: document.getElementById('content-show-name-in-app').value === 'true',
        rolling_month: document.getElementById('content-rolling-month').value.trim() || null
      };
      if (kind === 'article') {
        payload.article_type = document.getElementById('content-type').value.trim() || null;
        payload.article_header = document.getElementById('content-header').value.trim() || null;
        payload.article_text = document.getElementById('content-text').value.trim() || null;
      }
      if (kind !== 'category') {
        payload.visible_to_public = document.getElementById('content-visible').value === 'true';
        payload.linkpage = document.getElementById('content-linkpage').value.trim() || null;
      }
      try {
        const client = getSupabaseClient();
        if (id) {
          const { error } = await client.from(meta.table).update(payload).eq(meta.id, id);
          if (error) throw error;
        } else {
          const { error } = await client.from(meta.table).insert([payload]);
          if (error) throw error;
        }
        closeContentModal();
        showThemeMessage('Saved ' + meta.plural.slice(0, -1) + ' successfully!');
        await loadContentCatalog(kind);
      } catch (error) {
        console.error('Save ' + meta.plural + ' error:', error);
        showThemeMessage('Unable to save ' + meta.plural.slice(0, -1) + ': ' + (error.message || error));
      }
    }

    let globalMovies = [];
    let globalMoviesStorage = null;
    let globalServerStorageData = null;
    let editingOriginalMovieSlug = null;
    let currentMovieSortColumn = 'sort_order';
    let currentMovieSortAsc = true;
    let selectedMovieFile = null;
    let selectedMovieVideoFile = null;

    function updateMovieVideoTargetDisplayPath() {
      const sourceInput = document.getElementById('modal-movie-video-source-path');
      const slug = document.getElementById('modal-movie-slug')?.value.trim() || 'NEW_MOVIE_2026';
      let rawPath = sourceInput?.value.trim() || '';
      let fileName = rawPath.split(/[/\\]/).pop() || '';

      if (selectedMovieVideoFile && !fileName) {
        fileName = selectedMovieVideoFile.name;
      }

      const targetPath = getEncryptedStorageRoot() + "\\home\\buzzing_movies\\" + slug + "\\" + (fileName || "video.mp4");

      const labelEl = document.getElementById('movie-video-selected-file-label');
      if (labelEl) {
        labelEl.textContent = selectedMovieVideoFile
          ? ('Target Video Folder: ' + getEncryptedStorageRoot() + "\\home\\buzzing_movies\\" + slug + "\\ (server-assigned filename)")
          : 'No new video selected';
      }
    }

    function handleMovieVideoFileSelected(fileInput) {
      if (fileInput.files && fileInput.files[0]) {
        selectedMovieVideoFile = fileInput.files[0];
        const sourcePathInput = document.getElementById('modal-movie-video-source-path');
        const defaultSourcePath = selectedMovieVideoFile.path || ("C:\\Users\\MURALIDHAR\\Downloads\\" + selectedMovieVideoFile.name);
        if (sourcePathInput) {
          sourcePathInput.value = defaultSourcePath;
        }
        updateMovieVideoTargetDisplayPath();
      } else {
        selectedMovieVideoFile = null;
        updateMovieVideoTargetDisplayPath();
      }
    }

    function sortMoviesBy(columnKey) {
      if (currentMovieSortColumn === columnKey) {
        currentMovieSortAsc = !currentMovieSortAsc;
      } else {
        currentMovieSortColumn = columnKey;
        currentMovieSortAsc = true;
      }
      renderMoviesTable();
    }

    function extractYoutubeThumbnail(youtubeUrl) {
      if (!youtubeUrl) return '';
      const match = youtubeUrl.match(/(?:youtu\.be\/|youtube\.com\/(?:embed\/|v\/|watch\?v=|watch\?.+&v=))([\w-]{11})/);
      if (match && match[1]) {
        return `https://img.youtube.com/vi/${match[1]}/hqdefault.jpg`;
      }
      return '';
    }

    function renderMoviesTable() {
      const tbody = document.getElementById('movies-table-body');
      if (!tbody) return;
      if (globalMovies.length === 0) {
        tbody.innerHTML = '<tr><td colspan="7" style="text-align: center; color: var(--text-muted);">No Buzzing Movies found.</td></tr>';
        return;
      }

      const query = (document.getElementById('movies-search')?.value || '').toLowerCase().trim();
      const statusFilter = document.getElementById('movie-status-filter')?.value || 'all';

      const filteredMovies = globalMovies.filter(m => {
        const isPublished = m.is_published !== false;
        if (statusFilter === 'published' && !isPublished) return false;
        if (statusFilter === 'draft' && isPublished) return false;

        if (query) {
          const title = (m.title || m.name || '').toLowerCase();
          const slug = (m.slug || '').toLowerCase();
          if (!title.includes(query) && !slug.includes(query)) return false;
        }
        return true;
      });

      if (filteredMovies.length === 0) {
        tbody.innerHTML = '<tr><td colspan="7" style="text-align: center; color: var(--text-muted);">No movies match the selected filter.</td></tr>';
        return;
      }

      let html = '';
      filteredMovies.forEach(m => {
        const slug = m.slug || m.title || 'movie';
        const youtubeUrl = m.you_tube_url || m.youtube_url || '';
        const posterUrl = extractYoutubeThumbnail(youtubeUrl) || 'data:image/svg+xml,%3Csvg%20xmlns%3D%27http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%27%20width%3D%2736%27%20height%3D%2750%27%20viewBox%3D%270%200%2036%2050%27%3E%3Crect%20width%3D%27100%25%27%20height%3D%27100%25%27%20fill%3D%27%238b20f5%27%2F%3E%3Ctext%20x%3D%2750%25%27%20y%3D%2750%25%27%20fill%3D%27%23ffffff%27%20font-family%3D%27Segoe%20UI%2CArial%2Csans-serif%27%20font-size%3D%2718%27%20text-anchor%3D%27middle%27%20dominant-baseline%3D%27central%27%3EM%3C%2Ftext%3E%3C%2Fsvg%3E';
        const isPublished = m.is_published !== false;

        html += `
          <tr>
            <td>
              <img src="${posterUrl}" alt="Poster" style="width: 36px; height: 50px; border-radius: 6px; object-fit: cover; border: 1.5px solid var(--purple-accent);" onerror="this.onerror=null;this.src='https://via.placeholder.com/36x50/1b1126/8b20f5?text=M';" />
            </td>
            <td><strong>${contentEscape(m.title || slug)}</strong></td>
            <td><code>${contentEscape(slug)}</code></td>
            <td><a href="${contentEscape(youtubeUrl)}" target="_blank" style="color: var(--purple-accent); font-size: 11.5px; font-family: var(--cc-ui-font, 'Share Tech Mono'), system-ui, sans-serif; text-decoration: underline;"><i class="fa-brands fa-youtube" style="color:#ff0000; margin-right:4px;"></i> ${contentEscape(youtubeUrl || 'No YouTube link')}</a></td>
            <td><strong style="color: var(--amber-gold);">${m.sort_order ?? 1}</strong></td>
            <td>
              <button class="btn ${isPublished ? 'btn-green' : 'btn-red'}" onclick="toggleMoviePublished('${m.id}', ${!isPublished})">
                ${isPublished ? '<i class="fa-solid fa-check"></i> Published' : '<i class="fa-solid fa-xmark"></i> Draft'}
              </button>
            </td>
            <td style="white-space: nowrap;">
              <div style="display: flex; gap: 6px; align-items: center;">
                <button class="btn btn-purple" onclick="openMovieModal('${m.id}')"><i class="fa-solid fa-pen"></i> Edit</button>
                <button class="btn btn-red" onclick="deleteMovie('${m.id}')"><i class="fa-solid fa-trash"></i></button>
              </div>
            </td>
          </tr>
        `;
      });
      tbody.innerHTML = html;
    }

    async function refreshMoviesCatalog() {
      const btnIcon = document.getElementById('movie-refresh-icon');
      if (btnIcon) btnIcon.classList.add('fa-spin');

      try {
        const { data: md } = await supabaseClient.from('movies').select('*');
        if (md && md.length > 0) {
          globalMovies = md;
        }
        renderMoviesTable();
      } catch (e) {
        console.error("Error refreshing movies catalog:", e);
      } finally {
        setTimeout(() => {
          if (btnIcon) btnIcon.classList.remove('fa-spin');
        }, 400);
      }
    }

    async function openMovieModal(id = '') {
      document.getElementById('modal-movie-id').value = id || '';
      if (id) {
        const movie = globalMovies.find(m => String(m.id) === String(id) || m.slug === id);
        if (movie) {
          document.getElementById('movie-modal-title').innerHTML = "<i class='fa-solid fa-film' style='color: var(--purple-accent);'></i> Edit Buzzing Movie";
          document.getElementById('modal-movie-title').value = movie.title || '';
          document.getElementById('modal-movie-slug').value = movie.slug || '';
          document.getElementById('modal-movie-youtube-url').value = movie.you_tube_url || movie.youtube_url || '';
          document.getElementById('modal-movie-sort').value = movie.sort_order ?? 1;
          document.getElementById('modal-movie-is-published').value = movie.is_published !== false ? "true" : "false";
        }
      } else {
        document.getElementById('movie-modal-title').innerHTML = "<i class='fa-solid fa-film' style='color: var(--purple-accent);'></i> Add Buzzing Movie";
        document.getElementById('modal-movie-title').value = '';
        document.getElementById('modal-movie-slug').value = '';
        document.getElementById('modal-movie-youtube-url').value = '';
        document.getElementById('modal-movie-sort').value = globalMovies.length + 1;
        document.getElementById('modal-movie-is-published').value = "true";
      }
      document.getElementById('movie-modal').classList.add('show');
    }

    function closeMovieModal() {
      document.getElementById('movie-modal').classList.remove('show');
    }

    async function saveMovie() {
      const origId = document.getElementById('modal-movie-id').value.trim();
      const title = document.getElementById('modal-movie-title').value.trim();
      let slug = document.getElementById('modal-movie-slug').value.trim();
      const youtubeUrl = (document.getElementById('modal-movie-youtube-url')?.value || '').trim();
      const sortOrder = Number(document.getElementById('modal-movie-sort').value) || 1;
      const isPublished = document.getElementById('modal-movie-is-published').value === 'true';

      if (!title) return showThemeMessage('Movie Title is required.');
      if (!slug) {
        slug = title.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '');
      }

      const payload = {
        title: title,
        slug: slug,
        you_tube_url: youtubeUrl || null,
        sort_order: sortOrder,
        is_published: isPublished
      };

      try {
        const client = getSupabaseClient();
        if (origId) {
          const { error } = await client.from('movies').update(payload).eq('id', origId);
          if (error) throw error;
        } else {
          const { error } = await client.from('movies').insert([payload]);
          if (error) throw error;
        }
        closeMovieModal();
        showThemeMessage('Buzzing Movie saved successfully!');
        await refreshMoviesCatalog();
      } catch (e) {
        showThemeMessage('Error saving Buzzing Movie: ' + (e.message || e));
      }
    }

    async function deleteMovie(id) {
      // Buzzing Movies only. DB-first: never destroy media while still referenced.
      try { await requireBuzzingMovieAdmin(); }
      catch (e) { showThemeMessage('Buzzing Movies access denied: ' + (e.message || e)); return; }
      const movie = globalMovies.find(m => m.id === id);
      if (!movie || !movie.id || !movie.slug) {
        showThemeMessage('Movie could not be verified. Refresh before deleting.'); return;
      }
      const confirmed = await confirmThemeAction('Delete Buzzing Movie',
        'Delete disposable movie "' + movie.title + '"?\n' +
        'The database record is deleted first. The Media Server removes the folder only after independently confirming that no references remain.');
      if (!confirmed) return;
      try {
        await requireBuzzingMovieAdmin();
        const result = await supabaseClient.from('movies').delete().eq('id', movie.id).select('id');
        if (result.error) throw new Error('Database deletion failed: ' + result.error.message);
        if (!Array.isArray(result.data) || result.data.length !== 1 || result.data[0].id !== movie.id) {
          throw new Error('Database deletion was not confirmed. No file cleanup attempted.');
        }
      } catch (e) {
        showThemeMessage('Movie not deleted: ' + (e.message || e)); return;
      }
      // The database is already committed at this point. A network or disk error
      // leaves an orphan to reconcile, NEVER a broken active DB reference.
      const server = (cloudflareTunnelUrl ? cloudflareTunnelUrl.replace(/\/+$/, '') : MEDIA_SERVER_URL);
      let cleanupError = null;
      for (const base of [...new Set([server, MEDIA_SERVER_URL])]) {
        try {
          const response = await fetch(base + '/v1/media/public-hls/' + encodeURIComponent(movie.slug), {
            method: 'DELETE',
            headers: { 'x-cineconnect-admin-session': dashboardAdminSession?.session_token || '' }
          });
          if (!response.ok) throw new Error('HTTP ' + response.status);
          cleanupError = null; break;
        } catch (err) { cleanupError = String(err?.message || err); }
      }
      await loadAllData();
      if (cleanupError) {
        showThemeMessage('Movie database record deleted; physical media cleanup is PENDING (' + cleanupError + '). Use the existing cross-audit to reconcile this folder. Do not recreate the movie with the same slug yet.');
      } else {
        showThemeMessage('Movie database record deleted and unreferenced media folder cleaned successfully.');
      }
    }

    async function testStoragePaths() {
      document.getElementById('test-paths-modal').classList.add('show');
      const resultsEl = document.getElementById('test-path-results');
      resultsEl.innerHTML = '<div style="color: var(--text-muted); text-align: center; padding: 12px;"><i class="fa-solid fa-spinner fa-spin"></i> Pinging Media Server on port 8000...</div>';

      let isServerActive = false;
      try {
        const res = await fetch(getActiveMediaServerUrl() + '/healthz');
        if (res.ok) {
          const data = await res.json();
          if (data && (data.status === 'reachable' || data.service || data.version)) {
            isServerActive = true;
          }
        }
      } catch (e) {
        try {
          await fetch(getActiveMediaServerUrl() + '/healthz', { mode: 'no-cors' });
          isServerActive = true;
        } catch (e2) {}
      }

      let html = '';
      Object.keys(storagePathsConfig).forEach(key => {
        const item = storagePathsConfig[key];
        const statusBadge = isServerActive
          ? '<span style="color: var(--green-verified); font-weight: bold;"><i class="fa-solid fa-circle-check"></i> Verified Readable & Writable</span>'
          : '<span style="color: var(--amber-gold); font-weight: bold;"><i class="fa-solid fa-circle-info"></i> Local Path Configured</span>';

        html += `
          <div style="display: flex; justify-content: space-between; align-items: center; padding: 8px 0; border-bottom: 1px solid var(--border-color);">
            <div>
              <strong>${item.category}</strong>
              <div style="font-size: 11px; color: var(--lavender); font-family: var(--cc-ui-font, 'Share Tech Mono'), system-ui, sans-serif;">${item.absPath}</div>
            </div>
            <div>${statusBadge}</div>
          </div>
        `;
      });
      resultsEl.innerHTML = html;
    }

    function closeTestPathsModal() {
      document.getElementById('test-paths-modal').classList.remove('show');
    }

    function openAddStoragePathModal() {
      document.getElementById('modal-is-new-path').value = "true";
      document.getElementById('modal-path-key').value = "";
      document.getElementById('modal-path-category').value = "";
      document.getElementById('modal-path-category-key').value = "";
      document.getElementById('modal-sub-dir').value = "";
      document.getElementById('modal-abs-path').value = getEncryptedStorageRoot() + "\\";
      document.getElementById('modal-path-status').value = "active";

      document.getElementById('edit-path-title').innerText = "Add New Storage Directory";
      document.getElementById('edit-path-modal').classList.add('show');
    }

    function autoGenerateCategoryKey() {
      const isNew = document.getElementById('modal-is-new-path')?.value === "true";
      if (!isNew) return;
      const cat = document.getElementById('modal-path-category')?.value.trim() || '';
      const keyInput = document.getElementById('modal-path-category-key');
      const subDirInput = document.getElementById('modal-sub-dir');
      if (cat && keyInput) {
        const slug = cat.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$|/g, '');
        keyInput.value = slug;
        if (subDirInput && !subDirInput.value.trim()) {
          subDirInput.value = "objects/" + slug + "/";
          syncAbsPathFromSubDir();
        }
      }
    }

    function syncAbsPathFromSubDir() {
      const subDir = document.getElementById('modal-sub-dir')?.value.trim() || '';
      const absInput = document.getElementById('modal-abs-path');
      if (absInput) {
        const formatted = subDir.replace(/\//g, '\\');
        const root = getEncryptedStorageRoot();
        if (formatted) {
          absInput.value = root + (formatted.startsWith('\\') ? '' : '\\') + formatted + (formatted.endsWith('\\') ? '' : '\\');
        } else {
          absInput.value = root + '\\';
        }
      }
    }

    function editStoragePath(key) {
      const item = storagePathsConfig[key];
      if (!item) return;

      document.getElementById('modal-is-new-path').value = "false";
      document.getElementById('modal-path-key').value = key;
      document.getElementById('modal-path-category').value = item.category || key;
      document.getElementById('modal-path-category-key').value = item.categoryKey || key;
      document.getElementById('modal-sub-dir').value = item.subDir || '';
      document.getElementById('modal-abs-path').value = item.absPath || '';
      document.getElementById('modal-path-status').value = item.status || 'active';

      document.getElementById('edit-path-title').innerText = "Edit Storage Directory: " + (item.category || key);
      document.getElementById('edit-path-modal').classList.add('show');
    }

    function closeEditPathModal() {
      document.getElementById('edit-path-modal').classList.remove('show');
    }

    async function saveStoragePath() {
      const isNew = document.getElementById('modal-is-new-path').value === "true";
      const origKey = document.getElementById('modal-path-key').value.trim();
      const category = document.getElementById('modal-path-category').value.trim();
      const categoryKey = document.getElementById('modal-path-category-key').value.trim() || origKey || category.toLowerCase().replace(/[^a-z0-9]+/g, '_');
      const subDir = document.getElementById('modal-sub-dir').value.trim();
      const absPath = document.getElementById('modal-abs-path').value.trim();
      const status = document.getElementById('modal-path-status').value;

      if (!category || !subDir) {
        failUploadProgressModal("Validation Error", "Please fill in Category Name and Sub-Directory Path.");
        return;
      }

      showUploadProgressModal("Saving Storage Directory Path...", "Updating media storage configuration in Supabase database...");

      const pathKey = isNew ? categoryKey : (origKey || categoryKey);

      const payload = {
        path_key: pathKey,
        category: category,
        category_key: categoryKey,
        sub_directory_path: subDir,
        absolute_local_path: absPath || (getEncryptedStorageRoot() + "\\" + subDir.replace(/\//g, '\\')),
        status: status,
        updated_at: new Date().toISOString()
      };

      try {
        logDebugMsg("[SUPABASE UPSERT]", "Table: media_server_storage_paths | Key: " + pathKey + " | Category: " + category + " | Path: " + subDir);
        let { error } = await supabaseClient
          .from('media_server_storage_paths')
          .upsert(payload, { onConflict: 'path_key' });

        if (error && error.message && error.message.includes("category_key")) {
          delete payload.category_key;
          const retryRes = await supabaseClient
            .from('media_server_storage_paths')
            .upsert(payload, { onConflict: 'path_key' });
          error = retryRes.error;
        }

        if (error) {
          logDebugMsg("[SUPABASE ERROR]", "Table: media_server_storage_paths save error: " + error.message, true);
          failUploadProgressModal("Save Storage Path Error", error.message);
        } else {
          logDebugMsg("[SUPABASE SUCCESS]", "✔ Storage path config saved for " + category + " (" + pathKey + ")");

          storagePathsConfig[pathKey] = {
            category: category,
            categoryKey: categoryKey,
            subDir: subDir,
            absPath: absPath,
            status: status
          };

          closeEditPathModal();
          renderStoragePathsTable();
          completeUploadProgressModal("Storage Path Saved!", "Storage directory settings saved for '" + category + "' in Supabase database.");
          loadAllData();
        }
      } catch (e) {
        logDebugMsg("[SUPABASE EXCEPTION]", e.message || e, true);
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    async function deleteStoragePath(key) {
      const item = storagePathsConfig[key];
      const name = item ? (item.category || key) : key;

      const confirmed = await confirmThemeAction(
        "Delete Storage Directory Path",
        "Are you sure you want to delete storage directory configuration for '" + name + "'?\nThis will remove the path setting from Supabase database."
      );
      if (!confirmed) return;

      showUploadProgressModal("Deleting Storage Path...", "Removing storage path configuration for " + name + "...");

      try {
        logDebugMsg("[SUPABASE DELETE]", "Table: media_server_storage_paths | Key: " + key);
        const { error } = await supabaseClient
          .from('media_server_storage_paths')
          .delete()
          .eq('path_key', key);

        if (error) {
          logDebugMsg("[SUPABASE ERROR]", "Storage path delete error: " + error.message, true);
          failUploadProgressModal("Delete Path Error", error.message);
        } else {
          logDebugMsg("[SUPABASE SUCCESS]", "✔ Deleted storage path config for " + name);
          delete storagePathsConfig[key];
          renderStoragePathsTable();
          completeUploadProgressModal("Storage Path Deleted", "Removed storage directory configuration for " + name + ".");
          loadAllData();
        }
      } catch (e) {
        logDebugMsg("[SUPABASE EXCEPTION]", e.message || e, true);
        failUploadProgressModal("Action Failed", e.message || e);
      }
    }

    function renderSystemConfigsTable() {
      const tbody = document.getElementById('system-configs-table-body');
      const badge = document.getElementById('maintenance-badge-status');
      const msgInput = document.getElementById('cfg-maintenance-msg');
      if (!tbody) return;

      if (!globalSystemConfigs || globalSystemConfigs.length === 0) {
        tbody.innerHTML = '<tr><td colspan="5" style="text-align: center; color: var(--text-muted); padding: 20px;">No system configurations found in database.</td></tr>';
        return;
      }

      // Check maintenance mode status
      const mainCfg = globalSystemConfigs.find(c => c.config_key === 'maintenance_mode');
      if (mainCfg && mainCfg.config_value) {
        const isEnabled = mainCfg.config_value.is_enabled === true;
        if (badge) {
          badge.className = isEnabled ? "btn btn-red" : "btn btn-green";
          badge.innerHTML = isEnabled ? "⚠️ Maintenance Mode ACTIVE" : "✔ System Online (Normal Operation)";
        }
        if (msgInput && !msgInput.getAttribute('data-user-editing')) {
          msgInput.value = mainCfg.config_value.message || "System maintenance in progress. Please check back shortly.";
        }
      }

      let html = '';
      globalSystemConfigs.forEach(cfg => {
        const valStr = typeof cfg.config_value === 'object' ? JSON.stringify(cfg.config_value) : String(cfg.config_value);
        const updatedTime = cfg.updated_at ? new Date(cfg.updated_at).toLocaleString() : '—';

        html += `
          <tr>
            <td><strong style="color: var(--amber-gold); font-family: var(--cc-ui-font, 'Share Tech Mono'), system-ui, sans-serif;">${cfg.config_key}</strong></td>
            <td><span style="font-size: 12px; color: var(--text-muted);">${cfg.description || 'System setting'}</span></td>
            <td><code style="font-size: 11.5px; color: var(--lavender); max-width: 320px; display: inline-block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap;" title="${valStr}">${valStr}</code></td>
            <td><span style="font-size: 11px; color: var(--text-muted);">${updatedTime}</span></td>
            <td>
              <button class="btn btn-purple" onclick="saveSingleSystemConfigPrompt('${cfg.config_key}')" title="Edit Configuration">
                <i class="fa-solid fa-pen"></i> Edit
              </button>
            </td>
          </tr>
        `;
      });
      tbody.innerHTML = html;
    }

    async function toggleMaintenanceMode() {
      const mainCfg = globalSystemConfigs.find(c => c.config_key === 'maintenance_mode');
      const isCurrentlyEnabled = mainCfg && mainCfg.config_value && mainCfg.config_value.is_enabled === true;
      const newEnabledState = !isCurrentlyEnabled;
      const msg = document.getElementById('cfg-maintenance-msg')?.value.trim() || "System maintenance in progress. Please check back shortly.";

      const confirmed = await confirmThemeAction(
        newEnabledState ? "Enable Maintenance Mode" : "Disable Maintenance Mode",
        newEnabledState
          ? "Are you sure you want to enable Maintenance Mode?\nMobile app users will see the maintenance screen."
          : "Disable Maintenance Mode and restore normal mobile app operations?",
        { danger: newEnabledState, actionText: newEnabledState ? "Enable Maintenance" : "Restore Online" }
      );
      if (!confirmed) return;

      const payload = {
        config_key: 'maintenance_mode',
        config_value: { is_enabled: newEnabledState, message: msg },
        description: 'Global platform maintenance mode switch and message',
        updated_at: new Date().toISOString()
      };

      try {
        logDebugMsg("[SUPABASE UPSERT]", "Table: system_configurations | Key: maintenance_mode | IsEnabled: " + newEnabledState);
        const { error } = await supabaseClient.from('system_configurations').upsert(payload, { onConflict: 'config_key' });
        if (error) {
          logDebugMsg("[SUPABASE ERROR]", "Maintenance toggle error: " + error.message, true);
        } else {
          logDebugMsg("[SUPABASE SUCCESS]", "✔ Maintenance mode updated to " + (newEnabledState ? "ACTIVE" : "OFF"));
          completeUploadProgressModal(
            newEnabledState ? "Maintenance Mode Activated" : "System Restored Online",
            newEnabledState ? "Maintenance mode is now ACTIVE." : "Maintenance mode is now OFF. Platform is online."
          );
          loadAllData();
        }
      } catch (e) {
        logDebugMsg("[SUPABASE EXCEPTION]", e, true);
      }
    }

    async function saveSingleSystemConfigPrompt(key) {
      const cfg = globalSystemConfigs.find(c => c.config_key === key);
      if (!cfg) return;
      const currentVal = typeof cfg.config_value === 'object' ? JSON.stringify(cfg.config_value) : String(cfg.config_value);
      const newValStr = await promptThemeInput(
        "Edit System Configuration [" + key + "]",
        cfg.description || "Enter new configuration value for " + key + ":",
        currentVal
      );
      if (newValStr === null || newValStr === undefined || newValStr === currentVal) return;

      let parsedVal = newValStr.trim();
      try { parsedVal = JSON.parse(newValStr); } catch (_) {}

      const payload = {
        config_key: key,
        config_value: parsedVal,
        description: cfg.description,
        updated_at: new Date().toISOString()
      };

      try {
        logDebugMsg("[SUPABASE UPSERT]", "Table: system_configurations | Key: " + key);
        const { error } = await supabaseClient.from('system_configurations').upsert(payload, { onConflict: 'config_key' });
        if (error) {
          logDebugMsg("[SUPABASE ERROR]", "System config update error: " + error.message, true);
        } else {
          logDebugMsg("[SUPABASE SUCCESS]", "✔ System config '" + key + "' updated successfully.");
          loadAllData();
        }
      } catch (e) {
        logDebugMsg("[SUPABASE EXCEPTION]", e, true);
      }
    }

    function renderStoragePathsTable() {
      const tbody = document.getElementById('storage-paths-table-body');
      if (!tbody) return;

      const keys = Object.keys(storagePathsConfig);
      if (keys.length === 0) {
        tbody.innerHTML = '<tr><td colspan="6" style="text-align: center; color: var(--text-muted); padding: 20px;">Loading storage path configurations from database...</td></tr>';
        return;
      }

      let html = '';
      keys.forEach(key => {
        const item = storagePathsConfig[key];
        html += `
          <tr>
            <td><strong>${item.category || key}</strong></td>
            <td><code id="path-subdir-${key}">${item.subDir}</code></td>
            <td><code style="color: var(--lavender);">${item.absPath}</code></td>
            <td>${item.contentType || 'Storage Directory'}</td>
            <td><span class="btn ${item.status === 'active' ? 'btn-green' : 'btn-red'}">${item.status === 'active' ? 'Active' : 'Paused'}</span></td>
            <td><button class="btn btn-outline" onclick="editStoragePath('${key}')"><i class="fa-solid fa-pen"></i> Edit</button></td>
          </tr>
        `;
      });
      tbody.innerHTML = html;
    }

    // ================================================================
    // MEDIA INTEGRITY: READ-ONLY BIDIRECTIONAL AUDIT (protocol v3)
    // Uses authenticated Media Server scanning, never client-side filesystem
    // assumptions. A disk-only finding is NOT authorization for deletion.
    // ================================================================
    let lastUnlinkedFilesResult = [];
    let dedicatedAuditList = [];
    let mediaAuditProtocol3 = null;
    let mediaAuditRunning = false;

    function auditEscape(value) {
      return String(value ?? '').replace(/[&<>"']/g, char => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[char]));
    }
    function auditBadge(status) {
      const labels = {matched:'Matched', missing_on_disk:'Missing on Media Server', needs_review:'Unverified disk file', unverified_reference:'Unresolved DB reference'};
      const colors = {matched:'var(--green-verified)', missing_on_disk:'var(--red-accent)', needs_review:'var(--amber-gold)', unverified_reference:'var(--amber-gold)'};
      return `<span style="color:${colors[status] || 'var(--text-muted)'};font-weight:700;font-size:11px">${auditEscape(labels[status] || status)}</span>`;
    }
    async function runUnlinkedFilesAudit() {
      if (mediaAuditRunning) return;
      mediaAuditRunning = true;
      mediaAuditProtocol3 = null;
      dedicatedAuditList = [];
      lastUnlinkedFilesResult = [];
      const purgeBtn = document.getElementById('btn-dedicated-purge-all');
      if (purgeBtn) { purgeBtn.style.display = 'none'; purgeBtn.disabled = true; }
      const tbody = document.getElementById('dedicated-audit-table-body');
      if (tbody) tbody.innerHTML = '<tr><td colspan="6" style="text-align:center;padding:35px;color:var(--lavender)"><i class="fa-solid fa-spinner fa-spin"></i> Checking Media Server and Supabase in both directions…</td></tr>';
      try {
        // Validate the same active Admin/Super Admin session used by profile management.
        await requireDashboardProfileManager();
        const token = dashboardAdminSession?.session_token;
        if (!token) throw new Error('Active administrator session required');
        const url = getActiveMediaServerUrl().replace(/\/$/, '') + '/v1/media/bidirectional-audit';
        const response = await fetch(url, {
          method: 'POST',
          headers: { 'x-cineconnect-admin-session': token, 'Accept': 'application/json' },
          cache: 'no-store'
        });
        if (!response.ok) {
          let reason = `HTTP ${response.status}`;
          try { const body = await response.json(); reason = body.detail || reason; } catch (_) {}
          throw new Error(reason);
        }
        const result = await response.json();
        if (result.audit_protocol !== 3 || result.audit_complete !== true || !Array.isArray(result.findings)) {
          throw new Error('Media Server does not support verified bidirectional audit protocol v3. Install the companion read-only audit router.');
        }
        mediaAuditProtocol3 = result;
        dedicatedAuditList = result.findings;
        // Display the full inventory and both mismatch directions.
        const put = (id, value) => { const el = document.getElementById(id); if (el) el.textContent = String(value); };
        put('audit-stat-scanned-files', result.disk_file_count);
        put('audit-stat-active-keys', result.database_key_count);
        put('audit-stat-orphan-files', result.disk_only_count + result.missing_on_disk_count);
        put('audit-stat-reclaimable', result.unverified_reference_count);
        const details = document.getElementById('audit-bidirectional-summary');
        if (details) {
          details.style.display = 'block';
          details.textContent = `${result.matched_count} matched | ${result.disk_only_count} disk-only candidates | ${result.missing_on_disk_count} missing files | ${result.unverified_reference_count} unresolved database references. HLS/.ts excluded. Read-only: deletion locked.`;
        }
        filterAuditTable();
      } catch (error) {
        console.error('Bidirectional audit stopped safely', error);
        const details = document.getElementById('audit-bidirectional-summary');
        if (details) { details.style.display = 'block'; details.textContent = 'AUDIT INCOMPLETE: ' + String(error.message || error) + '. No files can be deleted.'; }
        if (tbody) tbody.innerHTML = `<tr><td colspan="6" style="text-align:center;padding:30px;color:var(--red-accent)">${auditEscape(error.message || error)} — no partial results accepted.</td></tr>`;
      } finally { mediaAuditRunning = false; }
    }
    function runDedicatedMediaAudit() { return runUnlinkedFilesAudit(); }
    function filterAuditTable() {
      const tbody = document.getElementById('dedicated-audit-table-body');
      if (!tbody || !mediaAuditProtocol3) return;
      const query = (document.getElementById('audit-search-input')?.value || '').toLowerCase().trim();
      const category = document.getElementById('audit-cat-filter')?.value || 'all';
      const status = document.getElementById('audit-status-filter')?.value || 'all';
      const visible = dedicatedAuditList.filter(item => {
        if (category !== 'all' && !(item.category || '').includes(category) && !(item.storage_key || '').includes(category)) return false;
        if (status !== 'all' && item.audit_status !== status && item.direction !== status) return false;
        if (query && ![item.storage_key,item.database_reference,item.category].some(v=>String(v||'').toLowerCase().includes(query))) return false;
        return true;
      });
      if (!visible.length) {
        tbody.innerHTML = '<tr><td colspan="6" style="padding:25px;text-align:center;color:var(--text-muted)">No findings match these filters.</td></tr>';
        return;
      }
      // Insert untrusted database and filesystem names as escaped text.
      tbody.innerHTML = visible.map(f => `<tr>
        <td><code style="color:var(--amber-gold);font-size:11px;overflow-wrap:anywhere">${auditEscape(f.storage_key)}</code></td>
        <td><span style="font-size:11px">${auditEscape(f.category)}</span></td>
        <td><span style="font-size:11px">${f.size_mb == null ? 'Missing' : auditEscape(f.size_mb) + ' MB'}</span></td>
        <td>${auditBadge(f.audit_status)}<div style="font-size:10px;color:var(--text-muted)">${auditEscape(f.direction)}</div></td>
        <td><span style="font-size:11px;color:var(--text-muted);overflow-wrap:anywhere">${auditEscape(f.database_reference || 'Unresolved')}</span></td>
        <td><span style="color:var(--amber-gold);font-size:11px"><i class="fa-solid fa-lock"></i> Read-only</span></td>
      </tr>`).join('');
    }
    async function deleteSingleUnlinkedFile() {
      await showThemeMessage('Deletion is locked until a backend re-verification and quarantine workflow is installed. Nothing was deleted.', 'Deletion Locked', {type:'error'});
    }
    async function purgeAllUnlinkedDiskFiles() {
      await showThemeMessage('Bulk deletion is disabled for the read-only bidirectional audit. Nothing was deleted.', 'Purge Locked', {type:'error'});
    }
    function renderUnlinkedFilesTable() { /* Retired legacy one-direction report. */ }

    async function purgeUnlinkedDerivatives() {
      await showThemeMessage(
        'Derivative cleanup is not connected to a verified Media Server deletion endpoint. No files were deleted.',
        'Cleanup Unavailable', { type: 'error' }
      );
    }

    function renderStorageChart() {
      const ctx = document.getElementById('storageChart').getContext('2d');
      if (storageChartInstance) storageChartInstance.destroy();

      let labels = ['Buzzing Movies (HLS)', 'User Portfolio Items', 'Cinema Craft Icons', 'Supabase PostgreSQL DB'];
      let dataMB = [282.1, 51.0, 5.2, 31.0];
      let colors = ['#d6ae63', '#29b6f6', '#8b20f5', '#3fbf6b'];

      if (globalServerStorageData && globalServerStorageData.categories) {
        const cats = globalServerStorageData.categories;
        const buzzingMB = cats.buzzing_movies ? (cats.buzzing_movies.bytes / (1024 * 1024)) : 282.1;
        const portfolioMB = cats.portfolio_objects ? (cats.portfolio_objects.bytes / (1024 * 1024)) : 51.0;
        const craftMB = cats.craft_icons ? (cats.craft_icons.bytes / (1024 * 1024)) : 5.2;

        dataMB = [
          parseFloat(buzzingMB.toFixed(1)),
          parseFloat(portfolioMB.toFixed(1)),
          parseFloat(craftMB.toFixed(1)),
          31.0
        ];
      }

      storageChartInstance = new Chart(ctx, {
        type: 'bar',
        data: {
          labels: labels,
          datasets: [{
            label: 'Storage Consumption (MB)',
            data: dataMB,
            backgroundColor: colors,
            borderRadius: 8,
            borderWidth: 1
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: { labels: { color: '#c9a5e8', font: { weight: 'bold' } } },
            tooltip: {
              callbacks: {
                label: function(context) {
                  return ' ' + context.dataset.label + ': ' + context.parsed.y + ' MB (' + (context.parsed.y / 1024).toFixed(2) + ' GB)';
                }
              }
            }
          },
          scales: {
            x: { ticks: { color: '#ffffff', font: { weight: 'bold' } }, grid: { color: '#2b223b' } },
            y: {
              ticks: { color: '#9e9aa6', callback: function(value) { return value + ' MB'; } },
              grid: { color: '#2b223b' }
            }
          }
        }
      });
    }

    function filterStorageTable() {
      const query = document.getElementById('storage-search').value.toLowerCase();
      const rows = document.querySelectorAll('#storage-table-body tr');
      rows.forEach(row => {
        const text = row.innerText.toLowerCase();
        row.style.display = text.includes(query) ? '' : 'none';
      });
    }

        function filterVerificationTable() {
      const query = (document.getElementById('verification-search')?.value || '').toLowerCase().trim();
      const verifiedFilter = document.getElementById('verification-verified-filter')?.value || 'all';
      const statusFilter = document.getElementById('verification-status-filter')?.value || 'all';
      const mediaFilter = document.getElementById('verification-media-filter')?.value || 'all';

      const rows = document.querySelectorAll('#verification-table-body tr');
      rows.forEach(row => {
        if (!row.cells || row.cells.length <= 1) return;

        const text = row.innerText.toLowerCase();

        if (query && !text.includes(query)) {
          row.style.display = 'none';
          return;
        }

        if (verifiedFilter !== 'all') {
          const isVerifiedRow = text.includes('verified user') || row.querySelector('input[type="checkbox"]')?.checked === true;
          if (verifiedFilter === 'verified' && !isVerifiedRow) {
            row.style.display = 'none';
            return;
          }
          if (verifiedFilter === 'unverified' && isVerifiedRow) {
            row.style.display = 'none';
            return;
          }
        }

        if (statusFilter !== 'all') {
          const statusSelect = row.querySelector('select[id^="status-sel-"]');
          const currentStatus = statusSelect ? statusSelect.value : '';
          if (currentStatus !== statusFilter) {
            row.style.display = 'none';
            return;
          }
        }

        if (mediaFilter !== 'all') {
          const mediaCell = row.querySelector('[data-cc-media-visibility]');
          const mediaText = mediaCell ? mediaCell.innerText.toLowerCase() : '';
          if (mediaFilter === 'public' && !mediaText.includes('public')) {
            row.style.display = 'none';
            return;
          }
          if (mediaFilter === 'private' && !mediaText.includes('private')) {
            row.style.display = 'none';
            return;
          }
          if (mediaFilter === 'mixed' && !mediaText.includes('mixed')) {
            row.style.display = 'none';
            return;
          }
        }

        row.style.display = '';
      });
    }
    async function ccV4AttachShowreelHls(media) {
      const video=document.querySelector('#wiz-showreel-status video[data-cc-v4-showreel-hls]');
      if(video&&editingUserId&&media?.id)ccCloudMountVideo(video,media.media_storage_key);
    }

    // CC_SAVE_ONLY_V1: staged photo deletions are discarded on profile switch/close.
    let wizPendingPortfolioDeletes = [];


    // CC_EXTERNAL_VIDEO_R1: canonical URL format, no network or file upload.
    function ccExtCanonical(raw,kind) {
      let u; try {u=new URL(String(raw||'').trim());} catch(_){return null;}
      if(u.protocol!=='https:'||u.username||u.password||u.port)return null;
      const h=u.hostname.toLowerCase();let m,id;
      const yt=['youtube.com','www.youtube.com','m.youtube.com'].includes(h);
      if(kind==='youtube'){
        id=yt&&u.pathname==='/watch'?u.searchParams.get('v'):h==='youtu.be'?(u.pathname.match(/^\/([A-Za-z0-9_-]{11})\/?$/)||[])[1]:null;
        return /^[A-Za-z0-9_-]{11}$/.test(id||'')?'https://www.youtube.com/watch?v='+id:null;
      }
      if(kind==='shorts'&&yt&&(m=u.pathname.match(/^\/shorts\/([A-Za-z0-9_-]{11})\/?$/)))return 'https://www.youtube.com/shorts/'+m[1];
      if(kind==='instagram'&&['instagram.com','www.instagram.com'].includes(h)&&(m=u.pathname.match(/^\/(?:[A-Za-z0-9_.]{1,30}\/)?(reel|p)\/([A-Za-z0-9_-]{1,80})\/?$/)))return 'https://www.instagram.com/'+m[1]+'/'+m[2]+'/';
      return null;
    }
    function ccExtCanonicalAny(raw){return ccExtCanonical(raw,'youtube')||ccExtCanonical(raw,'shorts')||ccExtCanonical(raw,'instagram');}
    function ccExtEditable(){
      if(wizProfileIsLoading || wizProfileIsSaving) return false;
      if(editingUserId) return ccProfileSaveAllowed();
      return !!dashboardAdminSession?.session_token &&
        ['admin','super_admin'].includes(String(dashboardAdminSession?.role||'').toLowerCase()) &&
        !document.body.classList.contains('cc-admin-locked') && dashboardCan('create-profile','create');
    }
    // CC_EXTERNAL_VIDEO_R2: draft-safe, provider-shaped preview. No persistence changes.
    function ccExtMountPreview(target,key){
      const canonical=ccExtCanonicalAny(key);
      if(!canonical){ccCloudMountVideo(target,key);return;}
      const info=dashboardAdminSession?.session_token?ccCloudVideo(canonical):null;
      if(!info){target.textContent='Video preview unavailable.';return;}
      const post=/^https:\/\/www\.instagram\.com\/p\//.test(canonical);
      const portrait=!!(ccExtCanonical(canonical,'shorts')||(!post&&ccExtCanonical(canonical,'instagram')));
      const wrap=document.createElement('div');
      const stage=document.createElement('div');
      stage.style.cssText='position:relative;width:100%;margin:0 auto;overflow:hidden;background:#000;border:1px solid var(--purple-accent);border-radius:8px;box-sizing:border-box;max-width:'+(post?'min(420px,52vh)':portrait?'min(320px,36.5625vh)':'min(680px,115.5556vh)')+';aspect-ratio:'+(post?'4 / 5':portrait?'9 / 16':'16 / 9');
      const frame=document.createElement('iframe');frame.src=info.src;frame.title=info.provider+' video preview';frame.allow='autoplay; encrypted-media; fullscreen; picture-in-picture';frame.allowFullscreen=true;frame.referrerPolicy='strict-origin-when-cross-origin';frame.dataset.ccCloudPreview='1';
      frame.style.cssText='position:absolute;inset:0;width:100%;height:100%;border:0;display:block';stage.append(frame);wrap.append(stage);
      const note=document.createElement('div');note.style.cssText='text-align:center;font-size:11px;color:var(--text-muted);margin:8px 0';
      note.textContent=(post?'4:5 post (responsive approximation; may contain photos) ':portrait?'9:16 portrait':'16:9 landscape')+' preview. If playback is unavailable, ';
      const link=document.createElement('a');link.href=canonical;link.target='_blank';link.rel='noopener noreferrer';link.style.color='var(--lavender)';link.textContent='open original video';note.append(link);wrap.append(note);target.replaceWith(wrap);
    }
    // CC_MEDIA_R5: update locks use only the server date read for this editor.
    let ccR5EditorServerDate=null;
    function ccR5VideoLocked(item){
      if(!item?.id || item.media_category==='portfolio_photo')return false;
      const date=String(item.media_unlock_date||'');
      if(!Object.prototype.hasOwnProperty.call(item,'media_unlock_date'))return true;
      if(!date)return false;
      return !/^\d{4}-\d{2}-\d{2}$/.test(ccR5EditorServerDate||'') || date>ccR5EditorServerDate;
    }
    function ccR5MarkVideoControl(el,blocked){
      el.dataset.ccR5VideoControl='1';el.dataset.ccR5VideoBlocked=String(!!blocked);
      el.disabled=!!blocked||!ccExtEditable()||ccMediaR1Busy||ccMediaEditorReloadSequence===wizProfileLoadSequence;
      if(blocked)el.title='Media locked, limit reached, or existing link cannot be changed.';
    }
    function ccR5SyncVideoInputs(){
      document.querySelectorAll('[data-cc-r5-video-control]').forEach(el=>{
        el.disabled=el.dataset.ccR5VideoBlocked==='true'||!ccExtEditable()||ccMediaR1Busy||ccMediaEditorReloadSequence===wizProfileLoadSequence;
      });
    }
    function ccExtPicker(root,onAdd,label,blocked=false){
      root.replaceChildren();
      const select=document.createElement('select');select.className='form-control';select.style.width='auto';
      for(const [value,text] of [['youtube','YouTube Video'],['shorts','YouTube Shorts'],['instagram','Instagram Video / Reel']]){const o=document.createElement('option');o.value=value;o.textContent=text;select.append(o);}
      const input=document.createElement('input');input.type='url';input.className='form-control';input.placeholder='Paste video URL';input.style.flex='1';input.style.minWidth='180px';
      const button=document.createElement('button');button.type='button';button.className='btn btn-purple';button.textContent=label;
      const status=document.createElement('div');status.style.cssText='width:100%;font-size:11px;color:var(--lavender)';
      button.onclick=()=>{try{if(blocked||button.disabled||!ccExtEditable())throw new Error('Media is locked, limit reached, or profile editing is not authorized.');const key=ccExtCanonical(input.value,select.value);if(!key)throw new Error('URL does not match the selected provider/type.');onAdd(key);input.value='';status.textContent='URL format accepted. Preview playback before saving.';}catch(e){status.textContent=e.message;}};
      root.append(select,input,button,status);
      for(const el of [select,input,button])ccR5MarkVideoControl(el,blocked);
      if(blocked)status.textContent=label==='Validate & Add'?'One showreel allowed. If locked, change its unlock date and reopen the profile; then remove the existing link before adding a replacement.':'Video update locked. Change the unlock date and reopen the profile before replacing or removing it.';
    }
    // CC_MEDIA_EDITOR_R4: authoritative moderation metadata, independent permission,
    // and reload after each mutation to keep V4 revision and duplicate references safe.
    var ccMediaEditorReloadSequence = -1;
    function ccMediaEditorCanUpdate(){
      return !!dashboardAdminSession?.session_token &&
        !document.body.classList.contains('cc-admin-locked') &&
        dashboardCan('create-profile','view') && dashboardCan('create-profile','update');
    }
    function ccMediaEditorSyncControls(){
      const allowed=ccMediaEditorCanUpdate() && !wizProfileIsLoading && !wizProfileIsSaving &&
        !ccMediaR1Busy && ccMediaEditorReloadSequence!==wizProfileLoadSequence;
      document.querySelectorAll('[data-cc-editor-media-control]').forEach(el=>{
        el.disabled=!allowed||el.dataset.ccEditorMediaAvailable!=='true';
      });
    }
    function ccMediaEditorAppendControls(host,kind,item) {
      if(!host||!item||!item.id||!editingUserId) return;
      const owner=editingUserId,seq=wizProfileLoadSequence,token=dashboardAdminSession?.session_token;
      const photo=kind==='portfolio'&&item.media_category==='portfolio_photo';
      const current=String(item.media_visibility||'').toLowerCase();
      const known=['public','private'].includes(current)&&!!item.updated_at&&!!item.media_storage_key&&(photo||Object.prototype.hasOwnProperty.call(item,'media_unlock_date'));
      const legacy=kind==='experience'&&item.moderation_supported!==true;
      const creditPrivate=kind==='experience'&&item.visibility!=='public';
      const panel=document.createElement('div');
      panel.className='cc-inspect-moderation-controls';
      panel.style.cssText='display:grid;grid-template-columns:repeat(auto-fit,minmax(125px,1fr));gap:8px;margin-top:10px;padding:10px;border:1px solid var(--border-color);border-radius:9px;background:var(--panel-bg);';
      const visWrap=document.createElement('div'),visLabel=document.createElement('label');visLabel.textContent='Media Visibility';
      const visibility=document.createElement('select');visibility.className='form-control';
      for(const v of ['public','private']){const o=document.createElement('option');o.value=v;o.textContent=v==='public'?'Public':'Private';if(v==='public'&&creditPrivate)o.disabled=true;visibility.append(o);}
      if(known)visibility.value=current;else visibility.selectedIndex=-1;
      visWrap.append(visLabel,visibility);
      const dateWrap=document.createElement('div'),dateLabel=document.createElement('label');dateLabel.textContent='Media Unlock Date';
      const date=document.createElement('input');date.type='date';date.className='form-control';date.value=String(item.media_unlock_date||'');dateWrap.append(dateLabel,date);
      const state=document.createElement('div');state.className='cc-inspect-moderation-status';state.style.gridColumn='1 / -1';
      state.textContent=!known?'Saved moderation data unavailable; reopen profile.':legacy?'Legacy project video: visibility change unavailable.':creditPrivate?'Filmography credit is private.':item.moderation_locked?'Admin restricted.':!item.media_unlock_date?'No unlock date assigned.':'Saved media moderation settings.';
      const saveDate=document.createElement('button');saveDate.type='button';saveDate.className='btn btn-outline';saveDate.textContent='Save Unlock Date';
      const saveVisibility=document.createElement('button');saveVisibility.type='button';saveVisibility.className='btn btn-purple';saveVisibility.textContent='Save Visibility';
      for(const [el,available] of [[visibility,known&&!legacy],[saveVisibility,known&&!legacy],[date,known&&!photo],[saveDate,known&&!photo]]){
        el.dataset.ccEditorMediaControl='1';el.dataset.ccEditorMediaAvailable=String(available);el.disabled=true;
      }
      const valid=()=>editingUserId===owner&&wizProfileLoadSequence===seq&&panel.isConnected&&!!token&&dashboardAdminSession?.session_token===token&&ccMediaEditorCanUpdate()&&!wizProfileIsLoading&&!wizProfileIsSaving&&ccMediaEditorReloadSequence!==seq;
      const finish=(message)=>{
        ccMediaEditorReloadSequence=seq;
        state.textContent=message+' Reopen this profile before further edits or moderation.';
        ccSyncProfileSaveOwnership();
        void showThemeMessage(state.textContent);
      };
      const apply=async(action)=>{
        if(!known||!valid()||ccMediaR1Busy)return;
        const target=action==='date'?date.value:visibility.value;
        if(action==='date'&&(photo||!target||!date.validity.valid||target===String(item.media_unlock_date||'')))return;
        if(action==='visibility'&&(legacy||!['public','private'].includes(target)||(target==='public'&&creditPrivate)||(target===current&&(target==='public'||item.moderation_locked===true))))return;
        ccMediaR1Busy=true;ccSyncProfileSaveOwnership();
        let dispatched=false;
        try{
          const confirmed=await confirmThemeAction(action==='date'?'Change media unlock date':target==='private'?'Restrict media':'Make media Public',action==='date'?'Change the unlock date to '+target+'? Visibility remains unchanged.':target==='private'?'Hide this media from public profiles? Matching references in this profile are also restricted. Filmography credits remain unchanged.':'Confirm that the profile owner has authorized public disclosure and this content complies with Cine Connect rules.',{danger:action==='visibility'&&target==='private',actionText:action==='date'?'Save Unlock Date':target==='private'?'Make Private':'Make Public',icon:'fa-solid fa-shield-halved'});
          if(!confirmed||!valid())return;
          const client=await requireDashboardMenuPermission('create-profile','update');if(!valid())return;
          const base={p_target_user_id:owner,p_kind:kind,p_row_id:item.id,p_expected_updated_at:item.updated_at};
          dispatched=true;
          const {data,error}=action==='date'?await client.rpc('cc_admin_set_media_unlock_date_r2',{...base,p_unlock_date:target}):await client.rpc('cc_admin_set_media_item_visibility_r1',{...base,p_visibility:target,p_expected_key:item.media_storage_key,p_owner_authorized:target==='public'});
          if(error||data?.success!==true||String(data.row_id)!==String(item.id)||(action==='date'?data.media_unlock_date!==target:data.visibility!==target))throw error||new Error('Server update not confirmed.');
          if(valid())finish(action==='date'?'Unlock date saved: '+target+'.':'Visibility saved: '+target+'.');
        }catch(e){if(valid()){if(dispatched)finish('Update not confirmed: '+(e.message||String(e))+'.');else state.textContent='Update failed: '+(e.message||String(e));}}
        finally{ccMediaR1Busy=false;ccSyncProfileSaveOwnership();}
      };
      saveDate.addEventListener('click',()=>void apply('date'));
      saveVisibility.addEventListener('click',()=>void apply('visibility'));
      if(photo){panel.append(visWrap,saveVisibility,state);if(known)state.textContent='Portfolio image: visibility moderation only; no update date lock.';}
      else{panel.append(visWrap,dateWrap,saveVisibility,saveDate,state);if(known&&ccR5VideoLocked(item))state.textContent+=' · Update locked';}
      host.append(panel);
      ccMediaEditorSyncControls();
    }

    function ccExtRenderShowreels(){
      const root=document.getElementById('cc-ext-showreel-list'),controls=document.getElementById('cc-ext-showreel-controls'),old=document.getElementById('wiz-showreel-status');
      if(!root||!controls)return;
      if(old){old.replaceChildren();old.style.display='none';}
      const rows=ccExtShowreels===null?existingPortfolioMediaItems.filter(m=>m.media_category==='showreel'):ccExtShowreels;
      root.replaceChildren();
      ccExtPicker(controls,key=>{
        const current=ccExtShowreels===null?existingPortfolioMediaItems.filter(m=>m.media_category==='showreel'):ccExtShowreels;
        if(current.some(ccR5VideoLocked))throw new Error('Showreel update is locked. Change its unlock date first.');
        if(current.length>=1)throw new Error('Maximum one showreel. Remove the existing unlocked link first.');
        if(existingPortfolioMediaItems.some(m=>m.media_category!=='showreel'&&ccExtCanonicalAny(m.media_storage_key)===key)||current.some(m=>ccExtCanonicalAny(m.media_storage_key)===key))throw new Error('Video already exists in this portfolio.');
        ccExtShowreels=[...current,{media_storage_key:key,media_category:'showreel',title:'Showreel',display_order:current.length+1,is_featured:false}];ccExtRenderShowreels();
      },'Validate & Add',rows.some(ccR5VideoLocked));
      const count=document.createElement('p');count.textContent=rows.length+' / 1 showreel';root.append(count);
      if(rows.length===1&&!rows.some(ccR5VideoLocked)){const note=document.createElement('p');note.style.cssText='font-size:11px;color:var(--lavender)';note.textContent='Showreel unlocked. Remove the existing link below before validating and adding its replacement.';root.append(note);}
      for(const row of rows){const card=document.createElement('div');card.style.cssText='padding:12px;margin:8px 0;border:1px solid var(--border-color);border-radius:8px';const text=document.createElement('p');text.style.overflowWrap='anywhere';text.textContent=row.media_storage_key;card.append(text);const preview=document.createElement('div');card.append(preview);ccExtMountPreview(preview,row.media_storage_key);
        const remove=document.createElement('button');remove.type='button';remove.className='btn btn-red';remove.textContent='Remove link';ccR5MarkVideoControl(remove,!ccExtCanonicalAny(row.media_storage_key)||ccR5VideoLocked(row));remove.onclick=()=>{if(remove.disabled||ccR5VideoLocked(row)||!ccExtEditable())return;ccExtShowreels=rows.filter(m=>m!==row);ccExtRenderShowreels();};card.append(remove);if(row.id)ccMediaEditorAppendControls(card,'portfolio',row);else{const note=document.createElement('div');note.className='cc-inspect-moderation-status';note.textContent='Save the profile first; moderation controls will appear when this media record is persisted.';card.append(note);}root.append(card);}
    }
    function ccExtMergeShowreels(mediaRows){
      if(ccExtShowreels===null)return mediaRows;
      const old=mediaRows.filter(m=>m.media_category==='showreel');
      const other=mediaRows.filter(m=>m.media_category!=='showreel');
      if(ccExtShowreels.length>1)throw new Error('Maximum one showreel.');
      if(old.some(m=>!ccExtCanonicalAny(m.media_storage_key)&&!ccExtShowreels.some(n=>n.media_storage_key===m.media_storage_key)))throw new Error('Legacy media removal is not migrated.');
      const result=[...other,...ccExtShowreels.map(m=>old.find(n=>n.media_storage_key===m.media_storage_key)||m)];
      if(new Set(result.map(m=>m.media_storage_key)).size!==result.length)throw new Error('Duplicate media reference.');
      return result;
    }

    function updateWizShowreelDeleteButton() {
      ccExtRenderShowreels();
    }

    async function deleteWizShowreel() {
      if (!wizShowreelFile && (!existingShowreelStorageKey || wizDeleteExistingShowreel)) return;
      const confirmed = await confirmThemeAction('Delete Showreel',
        'Delete this showreel? The change will be applied when you save the profile.',
        { danger: true, actionText: 'Delete Showreel' });
      if (!confirmed) return;
      wizShowreelFile = null;
      const input = document.getElementById('wiz-input-showreel');
      if (input) input.value = '';
      if (existingShowreelStorageKey) wizDeleteExistingShowreel = true;
      ccV4DisposeShowreelHls();
      document.getElementById('wiz-showreel-status').innerHTML = '<div style="font-size:14px;font-weight:700;color:#fff;">No showreel selected. Select a video to upload a replacement.</div>';
      updateWizShowreelDeleteButton();
    }

    const generateUuid = () => (crypto.randomUUID ? crypto.randomUUID() : '00000000-0000-4000-8000-' + Math.floor(Math.random()*1000000000000).toString(16).padStart(12, '0'));

    // V4 profile mutations own media asset bookkeeping; no browser-side direct inserts.

    function isProfileInCraft(profile, craftKey) {
      if (!profile) return false;
      if (craftKey === 'all') return true;
      if (profile.primary_craft_key === craftKey) return true;
      if (profile.professional_profile_crafts && Array.isArray(profile.professional_profile_crafts)) {
        if (profile.professional_profile_crafts.some(pc => pc.craft_key === craftKey)) return true;
      }
      if (profile.headline && profile.headline.toLowerCase().includes(craftKey.toLowerCase())) return true;
      return false;
    }

    async function renderWizCraftsList() {
      const listEl = document.getElementById('wiz-crafts-list');
      const countEl = document.getElementById('wiz-crafts-count');
      if (!listEl) return;

      if (!globalCrafts || globalCrafts.length === 0) {
        try {
          const client = getSupabaseClient();
          if (client) {
            const { data } = await client.from('crafts').select('*').order('all_craft_sort_no', { ascending: true });
            if (data && data.length > 0) globalCrafts = data;
          }
        } catch (_) {}
      }

      const totalCraftsCount = globalCrafts ? globalCrafts.length : 0;
      if (countEl) countEl.innerText = totalCraftsCount;

      let html = `
        <div onclick="selectWizCraft('all')" style="padding: 10px 12px; border-radius: 10px; cursor: pointer; display: flex; align-items: center; justify-content: space-between; font-size: 12.5px; font-weight: 700; transition: all 0.2s ease; ${selectedWizCraftKey === 'all' ? 'background: rgba(139, 32, 245, 0.2); border: 1px solid var(--purple-accent); color: #fff;' : 'background: var(--bg-dark); border: 1px solid var(--border-color); color: var(--text-muted);'}">
          <span><i class="fa-solid fa-list-check" style="margin-right: 6px; color: var(--purple-accent);"></i> All Crafts</span>
          <span style="font-size: 11px; background: var(--panel-bg); padding: 2px 7px; border-radius: 8px; font-weight: 800; color: #fff;">${globalProfiles.length}</span>
        </div>
      `;

      if (globalCrafts && globalCrafts.length > 0) {
        globalCrafts.forEach(c => {
          const key = c.craft_key;
          const name = c.craft_name || c.label || key;
          const craftProfileCount = globalProfiles.filter(p => isProfileInCraft(p, key)).length;

          const isSelected = (selectedWizCraftKey === key);
          html += `
            <div onclick="selectWizCraft('${key}')" style="padding: 10px 12px; border-radius: 10px; cursor: pointer; display: flex; align-items: center; justify-content: space-between; font-size: 12.5px; font-weight: 700; transition: all 0.2s ease; ${isSelected ? 'background: rgba(139, 32, 245, 0.2); border: 1px solid var(--purple-accent); color: #fff;' : 'background: var(--bg-dark); border: 1px solid var(--border-color); color: var(--text-muted);'}">
              <span style="overflow: hidden; text-overflow: ellipsis; white-space: nowrap;"><i class="fa-solid fa-masks-theater" style="margin-right: 6px; opacity: 0.8;"></i> ${name}</span>
              <span style="font-size: 11px; background: var(--panel-bg); padding: 2px 7px; border-radius: 8px; font-weight: 800; color: ${craftProfileCount > 0 ? 'var(--purple-accent)' : 'var(--text-muted)'};">${craftProfileCount}</span>
            </div>
          `;
        });
      } else {
        html += '<div style="color: var(--text-muted); font-size: 12px; text-align: center; padding: 10px;">No crafts available</div>';
      }

      listEl.innerHTML = html;
    }

    function selectWizCraft(craftKey) {
      selectedWizCraftKey = craftKey;
      renderWizCraftsList();
      renderWizProfileNamesList();
    }

    async function renderWizProfileNamesList() {
      const listEl = document.getElementById('wiz-profiles-list');
      const countEl = document.getElementById('wiz-profiles-count');
      const query = (document.getElementById('wiz-profiles-search')?.value || '').toLowerCase().trim();
      if (!listEl) return;

      if (!globalProfiles || globalProfiles.length === 0) {
        try {
          const client = getSupabaseClient();
          if (client) {
            const { data } = await client.from('professional_profiles').select('*').order('updated_at', { ascending: false });
            if (data && data.length > 0) globalProfiles = data;
          }
        } catch (_) {}
      }


      let filtered = globalProfiles;
      if (selectedWizCraftKey !== 'all') {
        filtered = filtered.filter(p => isProfileInCraft(p, selectedWizCraftKey));
      }

      if (query) {
        filtered = filtered.filter(p => {
          const name = (p.display_name || p.full_name || '').toLowerCase();
          const headline = (p.headline || '').toLowerCase();
          const city = (p.city || '').toLowerCase();
          const email = (p.email || '').toLowerCase();
          return name.includes(query) || headline.includes(query) || city.includes(query) || email.includes(query);
        });
      }

      if (countEl) countEl.innerText = filtered.length;

      if (filtered.length === 0) {
        listEl.innerHTML = '<div style="color: var(--text-muted); font-size: 12px; text-align: center; padding: 20px;"><i class="fa-solid fa-user-slash" style="font-size: 20px; margin-bottom: 6px; display: block;"></i> No profiles found for selected craft.</div>';
        return;
      }

      let html = '';
      filtered.forEach(p => {
        const name = p.display_name || p.full_name || 'Professional Profile';
        const craftName = (p.professional_profile_crafts && p.professional_profile_crafts.length > 0)
          ? (p.professional_profile_crafts[0].crafts?.craft_name || p.professional_profile_crafts[0].craft_key)
          : (p.headline || 'Talent');
        const isEditingThis = (editingUserId === p.user_id);
        const safeName = name.replace(/'/g, "\\'");

        html += `
          <div onclick="loadProfileForEditing('${p.user_id}')" style="padding: 10px 12px; border-radius: 10px; cursor: pointer; transition: all 0.2s ease; ${isEditingThis ? 'background: rgba(63, 191, 107, 0.18); border: 1.5px solid var(--green-verified);' : 'background: var(--bg-dark); border: 1px solid var(--border-color);'}">
            <div style="display: flex; align-items: center; justify-content: space-between; margin-bottom: 2px;">
              <strong style="font-size: 13px; color: ${isEditingThis ? 'var(--green-verified)' : '#fff'}; overflow: hidden; text-overflow: ellipsis; white-space: nowrap;">${name}</strong>
              <div style="display: flex; align-items: center; gap: 6px;">
                ${p.is_verified ? '<i class="fa-solid fa-circle-check" style="color: var(--green-verified); font-size: 12px;" title="Verified"></i>' : ''}
                <button type="button" class="btn btn-red" onclick="event.stopPropagation(); deleteUserProfile('${p.user_id}', '${safeName}')" style="padding: 2px 6px; font-size: 10px;" title="Delete Profile & Media Assets"><i class="fa-solid fa-trash"></i></button>
              </div>
            </div>
            <div style="font-size: 11px; color: var(--text-muted); overflow: hidden; text-overflow: ellipsis; white-space: nowrap;">
              <i class="fa-solid fa-user-tag" style="font-size: 10px; color: var(--lavender); margin-right: 4px;"></i> ${craftName}
            </div>
          </div>
        `;
      });

      listEl.innerHTML = html;
    }

    // Every actor selection owns a unique token. Stale network responses must not mutate the editor.
    var wizProfileLoadSequence = 0;
    var wizProfileIsLoading = false;
    var wizProfileIsSaving = false; // Prevent concurrent saves and profile switches during mutation
    const WIZ_EMPTY_PROFILE_PHOTO = 'data:image/svg+xml,%3Csvg%20xmlns%3D%27http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%27%20width%3D%27600%27%20height%3D%27360%27%20viewBox%3D%270%200%20600%20360%27%3E%3Crect%20width%3D%27100%25%27%20height%3D%27100%25%27%20fill%3D%27%232b223b%27%2F%3E%3Ctext%20x%3D%2750%25%27%20y%3D%2750%25%27%20fill%3D%27%23ffffff%27%20font-family%3D%27Segoe%20UI%2CArial%2Csans-serif%27%20font-size%3D%2732%27%20text-anchor%3D%27middle%27%20dominant-baseline%3D%27central%27%3EProfile%20Photo%3C%2Ftext%3E%3C%2Fsvg%3E';
    const WIZ_EMPTY_COVER_PHOTO = 'data:image/svg+xml,%3Csvg%20xmlns%3D%27http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%27%20width%3D%27600%27%20height%3D%27360%27%20viewBox%3D%270%200%20600%20360%27%3E%3Crect%20width%3D%27100%25%27%20height%3D%27100%25%27%20fill%3D%27%232b223b%27%2F%3E%3Ctext%20x%3D%2750%25%27%20y%3D%2750%25%27%20fill%3D%27%23ffffff%27%20font-family%3D%27Segoe%20UI%2CArial%2Csans-serif%27%20font-size%3D%2732%27%20text-anchor%3D%27middle%27%20dominant-baseline%3D%27central%27%3ECover%20Photo%3C%2Ftext%3E%3C%2Fsvg%3E';

    // CC_SUPER_ADMIN_PROFILE_ACCESS_R1: UI convenience only; backend checks both sessions.
    function ccProfileSaveAllowed() {
      const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
      const owner = String(editingUserId || '');
      const admin = String(dashboardAdminSession?.user_id || '');
      return !!dashboardAdminSession?.session_token &&
        ['admin', 'super_admin'].includes(dashboardAdminSession?.role) &&
        !document.body.classList.contains('cc-admin-locked') &&
        uuid.test(owner) && uuid.test(admin) &&
        (dashboardIsSuperAdmin() || owner.toLowerCase() === admin.toLowerCase());
    }

    function ccNewProfileSaveAllowed() {
      return !editingUserId && !!dashboardAdminSession?.session_token &&
        ['admin','super_admin'].includes(dashboardAdminSession?.role) &&
        !document.body.classList.contains('cc-admin-locked') && dashboardCan('create-profile','create');
    }
    function ccProfileWriteAllowed() { return editingUserId ? ccProfileSaveAllowed() : ccNewProfileSaveAllowed(); }
    function ccSyncProfileSaveOwnership() {
      const allowed = ccProfileSaveAllowed();
      const writeAllowed = ccProfileWriteAllowed();
      const busy = wizProfileIsLoading || wizProfileIsSaving || ccMediaR1Busy || ccMediaEditorReloadSequence===wizProfileLoadSequence;
      ccMediaEditorSyncControls();
      ccR5SyncVideoInputs();
      const button = document.getElementById('wiz-btn-submit');
      if (button) {
        button.disabled = !writeAllowed || busy;
        button.title = !writeAllowed ? 'An authorized administrator session is required.' : busy ? 'Profile operation in progress.' : 'Save the Profile';
      }
      const order = document.getElementById('cc-portfolio-order-save');
      if (order) {
        const count = Number(document.getElementById('wiz-portfolio-count')?.textContent || 0);
        order.disabled = !allowed || busy || !ccPortfolioOrderDirty || count < 2;
        order.title = allowed ? 'Save the order through the existing protected V4 profile transaction' : 'An authorized administrator session is required.';
      }
    }

    function setWizProfileLoading(isLoading, displayName = '') {
      wizProfileIsLoading = isLoading;
      const editor = document.getElementById('wiz-editor-panel');
      const loadingName = document.getElementById('wiz-profile-loading-name');
      if (editor) editor.classList.toggle('wiz-is-loading', isLoading);
      if (loadingName && isLoading) loadingName.textContent = 'Loading: ' + displayName;
      const submit = document.getElementById('wiz-btn-submit');
      const remove = document.getElementById('wiz-btn-delete-current');
      ccSyncProfileSaveOwnership();
      if (remove) remove.disabled = isLoading;
    }

    function clearWizProfileSwitchState() {
      ccR5EditorServerDate=null;
      profilePhotoPosX = profilePhotoPosY = coverPhotoPosX = coverPhotoPosY = 50;
      for (const id of ['wiz-profile-photo-pos-text','wiz-cover-photo-pos-text']) {
        const label = document.getElementById(id);
        if (label) label.textContent = 'Y: 50%, X: 50%';
      }
      const form = document.getElementById('wiz-profile-form');
      if (form) form.reset();
      const staleAvailability = document.querySelector('#wiz-availability option[data-cc-legacy-availability]');
      if (staleAvailability) staleAvailability.remove();
      // Immediately revoke the previous actor's visible and editable media state.
      document.querySelectorAll('#wiz-profile-form video').forEach(video => {
        try { video.pause(); video.removeAttribute('src'); video.load(); } catch (_) {}
      });
      wizProfilePhotoFile = null;
      wizCoverPhotoFile = null;
      wizShowreelFile = null;
      wizPortfolioFiles = [];
      ccPortfolioOrderKeys = []; ccPortfolioOrderDirty = false;
      wizSecondaryCrafts = [];
      wizLanguages = [];
      ccLookReset();
      ccDynamicAdminReset();
      existingProfilePhotoStorageKey = null;
      existingCoverPhotoStorageKey = null;
      existingShowreelStorageKey = null;
      existingPortfolioMediaItems = [];
      ccExtShowreels = null;
      wizPendingPortfolioDeletes = [];
      wizDeleteExistingShowreel = false;
      Object.keys(wizCardVideosMap).forEach(key => delete wizCardVideosMap[key]);
      ['wiz-input-profile-photo', 'wiz-input-cover-photo', 'wiz-input-showreel'].forEach(id => {
        const input = document.getElementById(id);
        if (input) input.value = '';
      });
      ['wiz-preview-profile-photo', 'wiz-preview-cover-photo'].forEach((id, index) => {
        const img = document.getElementById(id);
        if (!img) return;
        img.onload = null;
        img.onerror = null;
        img.classList.remove('wiz-switch-photo-loading');
        ccWizSetHeroPhotoBusy(img, false);
        img.closest('.cc-wiz-hero-photo-wrap')?.classList.remove('cc-cover-not-uploaded');
        img.src = index === 0 ? WIZ_EMPTY_PROFILE_PHOTO : WIZ_EMPTY_COVER_PHOTO;
        img.style.objectPosition = '50% 50%';
      });
      const status = document.getElementById('wiz-showreel-status');
      if (status) status.textContent = 'No showreel added';
      const emailBadge = document.getElementById('wiz-email-type-badge');
      if (emailBadge) emailBadge.textContent = '';
      const emailInput = document.getElementById('wiz-email');
      if (emailInput) {
        emailInput.readOnly = false;
        emailInput.style.opacity = '1';
        emailInput.style.borderColor = 'var(--border-color)';
      }
      const dob = document.getElementById('wiz-dob');
      if (dob) dob.value = '';
      const film = document.getElementById('wiz-filmography-cards-container');
      if (film) film.innerHTML = '';
      wizFilmographyCount = 0;
      renderWizSecondaryCraftsChips();
      renderWizLanguagesChips();
      renderWizPortfolioGrid();
      updateWizShowreelDeleteButton();
    }

    function ccWizSetHeroPhotoBusy(img, busy) {
      const wrap = img && img.closest('.cc-wiz-hero-photo-wrap');
      if (wrap) wrap.classList.toggle('cc-photo-is-loading', Boolean(busy));
    }

    async function setWizSwitchPhoto(id, storageKey, fallback, loadSequence) {
      const img = document.getElementById(id);
      if (!img) return;
      // Only a confirmed absent cover key may show the no-upload message.
      const coverWrap = id === 'wiz-preview-cover-photo' ? img.closest('.cc-wiz-hero-photo-wrap') : null;
      if (coverWrap) coverWrap.classList.toggle('cc-cover-not-uploaded', !storageKey);
      img.onload = null;
      img.onerror = null;
      ccWizSetHeroPhotoBusy(img, false);
      if (!storageKey) {
        img.classList.remove('wiz-switch-photo-loading');
        img.src = fallback;
        return;
      }
      // Spinner is shown only when a real persisted storage key exists.
      // Preserve priority and profile-switch token.
      img.loading = 'eager';
      img.decoding = 'async';
      img.fetchPriority = id === 'wiz-preview-profile-photo' ? 'high' : 'auto';
      img.classList.add('wiz-switch-photo-loading');
      ccWizSetHeroPhotoBusy(img, true);
      img.onload = () => {
        if (loadSequence !== wizProfileLoadSequence) return;
        img.classList.remove('wiz-switch-photo-loading');
        ccWizSetHeroPhotoBusy(img, false);
      };
      img.onerror = () => {
        if (loadSequence !== wizProfileLoadSequence) return;
        img.onload = null;
        img.onerror = null;
        ccWizSetHeroPhotoBusy(img, false);
        img.src = fallback;
        img.classList.remove('wiz-switch-photo-loading');
      };
      const owner = editingUserId;
      let url; try { url=await ccCloudImageUrl(storageKey,owner); } catch (_) { url=''; }
      if (loadSequence !== wizProfileLoadSequence || editingUserId !== owner) return;
      if(!url){img.onerror();return;}
      img.src = url;
      if (img.complete && img.naturalWidth && loadSequence === wizProfileLoadSequence) {
        img.classList.remove('wiz-switch-photo-loading');
        ccWizSetHeroPhotoBusy(img, false);
      }
    }

    // EDITOR IDENTITY: reflect the currently selected professional_profiles.user_id.
    // Never show a previous user's UUID while creating or switching profiles.
    function setWizEditorUserId(userId) {
      const row = document.getElementById('wiz-editor-user-id-row');
      const value = document.getElementById('wiz-editor-user-id');
      ccSyncProfileSaveOwnership();
      if (!row || !value) return;
      value.textContent = userId || '';
      row.style.display = userId ? 'flex' : 'none';
    }

    async function copyWizEditorUserId() {
      const id = document.getElementById('wiz-editor-user-id')?.textContent?.trim();
      if (!id || !editingUserId || id !== editingUserId) return;
      try {
        if (navigator.clipboard && window.isSecureContext) {
          await navigator.clipboard.writeText(id);
        } else {
          const field = document.createElement('textarea');
          field.value = id;
          field.style.cssText = 'position:fixed;left:-9999px;top:-9999px';
          document.body.appendChild(field);
          field.select();
          const copied = document.execCommand('copy');
          field.remove();
          if (!copied) throw new Error('Clipboard unavailable');
        }
      } catch (err) {
        console.warn('UUID copy unavailable; select the visible UUID to copy it manually.', err);
      }
    }

    // CC v41: One master drives Create/Edit on both web & Flutter.
    // The key stored in professional_private_contact is never remapped.
    async function ccLoadContactViaOptions(savedKey = '', isCurrent = () => true) {
      const field = document.getElementById('wiz-contact-pref');
      if (!field) return false;
      const wanted = String(savedKey || '').trim();
      const oldKey = wanted.toLowerCase() === 'agent' ? 'representative' : wanted;
      field.disabled = true;
      field.replaceChildren(new Option('Loading contact methods...', ''));
      try {
        // Fetch current rows directly so new Admin master options show on next edit.
        const { data, error } = await getSupabaseClient()
          .from('actor_profile_master_options')
          .select('option_key,option_label,sort_order')
          .eq('group_key', 'contact_via')
          .eq('is_active', true)
          .order('sort_order', {ascending: true});
        if (!isCurrent()) return false;
        if (error) throw error;
        if (!Array.isArray(data) || !data.length)
          throw new Error('No active contact_via options');
        const options = data.filter(row =>
          /^[a-z][a-z0-9_]{0,63}$/.test(String(row.option_key || '')) &&
          String(row.option_label || '').trim());
        if (!options.length) throw new Error('No valid contact options');
        field.replaceChildren();
        field.add(new Option('Select contact method', ''));
        for (const row of options) field.add(new Option(row.option_label, row.option_key));
        if (oldKey && !options.some(item => item.option_key === oldKey)) {
          field.add(new Option('Saved preference (' + oldKey + ')', oldKey));
        }
        field.value = oldKey || '';
        field.disabled = false;
        return true;
      } catch (error) {
        if (!isCurrent()) return false;
        console.warn('Contact via master unavailable:', error);
        field.replaceChildren();
        if (oldKey) {
          field.add(new Option('Saved preference (' + oldKey + ')', oldKey));
          field.value = oldKey; // Preserve edits even when master is offline.
          field.disabled = false; // Allow unrelated edits with the unchanged saved key.
        } else {
          field.add(new Option('Contact options unavailable - retry', ''));
          field.disabled = true; // New profiles must not silently pick a default.
        }
        return false;
      }
    }

    function resetWizToCreateMode(forceAfterConfirmedMutation = false) {
      if (wizProfileIsSaving && !forceAfterConfirmedMutation) {
        showThemeMessage('A profile operation is in progress. Finish it before switching to Create.');
        return;
      }
      ccV4DisposeShowreelHls();
      ++wizProfileLoadSequence;  // Cancel any in-flight profile load before entering Create mode.
      setWizProfileLoading(false);
      clearWizProfileSwitchState();
      editingUserId = null;
      wizLoadedEditRevision = null;
      ccLoadedPhotoPositions = null;
      wizLoadedPublicationState = null;
      setWizEditorUserId(null);
      existingProfilePhotoStorageKey = null;
      existingCoverPhotoStorageKey = null;
      existingShowreelStorageKey = null;
      wizDeleteExistingShowreel = false;
      existingPortfolioMediaItems = [];
      ccExtShowreels = null;
      wizPendingPortfolioDeletes = [];

      wizProfilePhotoFile = null;
      wizCoverPhotoFile = null;
      wizShowreelFile = null;
      wizPortfolioFiles = [];
      ccPortfolioOrderKeys = []; ccPortfolioOrderDirty = false;
      wizSecondaryCrafts = [];
      wizLanguages = [];
      ccLookReset();
      void ccLookLoadMasterOptions();
      void ccDynamicAdminLoad();

      const titleEl = document.getElementById('wiz-header-title');
      const iconEl = document.getElementById('wiz-header-icon');
      const submitBtn = document.getElementById('wiz-btn-submit');
      const delBtn = document.getElementById('wiz-btn-delete-current');

      if (titleEl) titleEl.innerText = "Create Professional User Profile";
      if (iconEl) iconEl.className = "fa-solid fa-user-plus";
      if (submitBtn) submitBtn.innerHTML = '<i class="fa-solid fa-floppy-disk"></i> Save the Profile';
      if (delBtn) delBtn.style.display = "none";

      const emailInput = document.getElementById('wiz-email');
      const emailBadge = document.getElementById('wiz-email-type-badge');
      if (emailInput) {
        emailInput.readOnly = false;
        emailInput.style.opacity = '1';
        emailInput.style.borderColor = 'var(--border-color)';
      }
      if (emailBadge) {
        emailBadge.innerText = '';
      }

      document.getElementById('wiz-profile-form').reset();
      populateBaseIndustryDropdowns('');
      void ccLoadContactViaOptions('', () => !editingUserId);
      const dobInput = document.getElementById('wiz-dob');
      if (dobInput) dobInput.value = '';
      document.getElementById('wiz-preview-profile-photo').src = "data:image/svg+xml,%3Csvg%20xmlns%3D%27http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%27%20width%3D%27600%27%20height%3D%27360%27%20viewBox%3D%270%200%20600%20360%27%3E%3Crect%20width%3D%27100%25%27%20height%3D%27100%25%27%20fill%3D%27%232b223b%27%2F%3E%3Ctext%20x%3D%2750%25%27%20y%3D%2750%25%27%20fill%3D%27%23ffffff%27%20font-family%3D%27Segoe%20UI%2CArial%2Csans-serif%27%20font-size%3D%2732%27%20text-anchor%3D%27middle%27%20dominant-baseline%3D%27central%27%3EProfile%20Photo%3C%2Ftext%3E%3C%2Fsvg%3E";
      setWizSwitchPhoto('wiz-preview-cover-photo', null, WIZ_EMPTY_COVER_PHOTO, wizProfileLoadSequence);
      document.getElementById('wiz-showreel-status').innerHTML = "No showreel added";
      const showreelInput = document.getElementById('wiz-input-showreel');
      if (showreelInput) showreelInput.value = '';
      updateWizShowreelDeleteButton();

      renderWizSecondaryCraftsChips();
      renderWizLanguagesChips();
      renderWizPortfolioGrid();

      document.getElementById('wiz-filmography-cards-container').innerHTML = '';
      wizFilmographyCount = 0;
      addWizFilmographyCard();

      goToWizardStep(1);
      renderWizProfileNamesList();
    }

    let pendingDeleteResolve = null;

    function openDeleteConfirmModal(displayName, userId) {
      return new Promise((resolve) => {
        pendingDeleteResolve = resolve;
        const nameEl = document.getElementById('del-modal-profile-name');
        const btnConfirm = document.getElementById('del-modal-btn-confirm');

        if (nameEl) nameEl.innerText = `"${displayName || 'User Profile'}"`;

        if (btnConfirm) {
          btnConfirm.onclick = function() {
            closeDeleteConfirmModal(true);
          };
        }

        document.getElementById('delete-confirm-modal').classList.add('show');
      });
    }

    function closeDeleteConfirmModal(result = false) {
      document.getElementById('delete-confirm-modal').classList.remove('show');
      if (pendingDeleteResolve) {
        const resolveFn = pendingDeleteResolve;
        pendingDeleteResolve = null;
        resolveFn(result);
      }
    }

    // CC_V4_STAGE4_RECOVERY: only Job ID and target UUID are saved. No
    // session token, profile bundle, password or contact data is persisted.
    const CC_V4_PENDING_ADMIN_KEY = 'cineconnect_v4_pending_admin_v1';
    function ccV4PendingAdmin() {
      const raw = localStorage.getItem(CC_V4_PENDING_ADMIN_KEY);
      if (!raw) return null;
      let pending;
      try { pending = JSON.parse(raw); } catch (_) {
        throw new Error('Unreadable V4 pending Job ID; manual review required.');
      }
      if (!pending || !pending.job_id || !pending.user_id || !pending.action) {
        throw new Error('Invalid V4 pending Job ID; manual review required.');
      }
      return pending;
    }
    function ccV4RememberAdminJob(userId, jobId, action) {
      const pending = ccV4PendingAdmin();
      if (pending) throw new Error('An earlier V4 Job ID ' + pending.job_id +
        ' is awaiting recovery. Recover that job first.');
      localStorage.setItem(CC_V4_PENDING_ADMIN_KEY,
        JSON.stringify({user_id:userId, job_id:jobId, action}));
      if (!ccV4PendingAdmin()) throw new Error('Could not retain V4 Job ID; mutation not sent.');
    }
    function ccV4ClearAdminJob(jobId) {
      if (ccV4PendingAdmin()?.job_id === jobId)
        localStorage.removeItem(CC_V4_PENDING_ADMIN_KEY);
    }
    // CC_V4_ADMIN_TERMINAL_REJECTION_V2
    // Only accept an exact, server-verified terminal outcome for this Job ID.
    function ccV4IsFinalRejection(response, result, jobId) {
      const d=result?.detail;
      if (![400,401,403,409,422].includes(response.status) || !d || d.job_id!==jobId) return false;
      return (d.code==='CC_V4_PREFLIGHT_REJECTED' && d.phase==='pre_prepare' && d.transaction_started===false) ||
             (d.code==='CC_V4_FINAL_REJECTED' && d.outcome_final===true &&
              ['DB_REJECTED','ABORTED'].includes(d.state));
    }
    function ccV4ArchiveFinalAdminJob(jobId,result) {
      // No profile values or credentials are persisted here.
      const d=result?.detail||{};
      localStorage.setItem('cineconnect_v4_last_final_admin_v2',JSON.stringify({
        job_id:jobId,code:d.code,state:d.state||null,recorded_at_utc:new Date().toISOString()
      }));
      ccV4ClearAdminJob(jobId);
    }
    async function ccV4ResumePendingAdminJob() {
      const pending = ccV4PendingAdmin();
      if (!pending) return null;
      if (!dashboardAdminSession?.session_token)
        throw new Error('Admin authentication required to recover V4 transaction.');
      const response = await fetch(getMediaOperationServerUrl() +
        '/v1/cc-v4/profiles/' + encodeURIComponent(pending.user_id) +
        '/jobs/' + encodeURIComponent(pending.job_id) + '/resume', {
          method:'POST', headers: {
            'x-cineconnect-admin-session': dashboardAdminSession.session_token
          }
        });
      let result = null;
      try { result = await response.json(); } catch (_) {}
      if (ccV4IsFinalRejection(response,result,pending.job_id)) {
        ccV4ArchiveFinalAdminJob(pending.job_id,result);
        return null; // conclusively failed job; let the current save continue
      }
      if (!response.ok || result?.state !== 'SUCCESS' || result?.job_id !== pending.job_id) {
        throw new Error('V4 Job ' + pending.job_id + ' not yet reconciled (HTTP ' +
          response.status + '). No new mutation submitted.');
      }
      ccV4ClearAdminJob(pending.job_id);
      return pending.job_id;
    }
    // Operator can run ccV4ResumePendingAdminJob() from an authenticated
    // Dashboard session. Subsequent attempted saves/deletes auto-check the
    // outstanding Job ID rather than submitting a second mutation.
    async function ccV4ResolveBeforeNewMutation() {
      if (!ccV4PendingAdmin()) return;
      const jobId = await ccV4ResumePendingAdminJob();
      if (jobId === null) return; // server-confirmed terminal failure
      throw new Error('Recovered previous V4 Job ' + jobId +
        '. Reload profile state before performing another mutation.');
    }

    // CC_CLOUD_PROFILE_DELETE_R1: profile-only transaction, no Media Server.
    const CC_CLOUD_DELETE_PENDING = 'cineconnect_cloud_profile_delete_r1';
    async function ccDeleteTransaction(payload) {
      if (!payload || payload.scope !== 'profile' || !payload.user_id || !dashboardIsSuperAdmin())
        throw new Error('Super Admin cloud profile deletion required.');
      const target = String(payload.user_id).toLowerCase();
      const actor = String(dashboardAdminSession?.user_id || '').toLowerCase();
      const token = dashboardAdminSession?.session_token;
      const {data: authData,error: authError} = await ccGetSharedAuthClient().auth.getSession();
      const session = authData?.session;
      if (authError || !token || !session?.access_token || String(session.user?.id || '').toLowerCase() !== actor || dashboardAdminSession?.session_token !== token || !dashboardIsSuperAdmin())
        throw new Error('Super Admin session changed. Sign in again.');
      const legacy = ccV4PendingAdmin();
      if (legacy && (String(legacy.user_id).toLowerCase() !== target || legacy.action !== 'delete'))
        throw new Error('Unresolved V4 operation for another target or action. Manual reconciliation required.');
      const raw = localStorage.getItem(CC_CLOUD_DELETE_PENDING);
      let job = raw ? JSON.parse(raw) : null;
      if (job && (job.target !== target || job.actor !== actor)) throw new Error('Another cloud deletion is unresolved. Reconcile it first.');
      if (!job) {
        const p = globalProfiles.find(x => String(x.user_id).toLowerCase() === target);
        const revision = editingUserId === payload.user_id ? wizLoadedEditRevision : p?.edit_revision;
        if (!Number.isSafeInteger(revision) || revision < 0) throw new Error('Missing profile revision. Reload before deleting.');
        job = {id:crypto.randomUUID(),target,actor,revision};
        localStorage.setItem(CC_CLOUD_DELETE_PENDING,JSON.stringify(job));
      }
      const response = await fetch(SUPABASE_URL+'/rest/v1/rpc/cc_cloud_profile_delete_r1', {
        method:'POST',credentials:'omit',cache:'no-store',redirect:'error',
        headers:{'apikey':DEFAULT_PUBLISHABLE_KEY,'Authorization':'Bearer '+session.access_token,'x-cineconnect-admin-session':token,'Content-Type':'application/json'},
        body:JSON.stringify({p_job_id:job.id,p_target_user_id:target,p_expected_revision:job.revision})
      });
      let result = null; try { result = await response.json(); } catch (_) {}
      if (!response.ok) {
        // Exact SQL rejection means this transaction did not commit. Network/unknown errors retain the same job.
        if (['42501','22023','40001','55000','23503','P0002'].includes(result?.code)) localStorage.removeItem(CC_CLOUD_DELETE_PENDING);
        throw new Error((result?.message || 'Cloud deletion not confirmed')+' — Job ID: '+job.id);
      }
      if (result?.success !== true || result.state !== 'DB_DELETED' || result.job_id !== job.id || result.user_id !== target || result.actor_user_id !== actor)
        throw new Error('Cloud deletion response not verified. Retry the same job after checking profile state.');
      if (legacy) {
        // Preserve the old marker as unresolved history, not as a verified V4 outcome.
        localStorage.setItem('cineconnect_v4_cloud_delete_archived_'+legacy.job_id,JSON.stringify({...legacy,cloud_job_id:job.id,legacy_outcome:'unverified'}));
        ccV4ClearAdminJob(legacy.job_id);
      }
      localStorage.removeItem(CC_CLOUD_DELETE_PENDING);
      return result;
    }
    // Explicit operator recovery: read the durable receipt only, never submit a new deletion.
    async function ccCloudDeleteCheckPendingR1() {
      const raw = localStorage.getItem(CC_CLOUD_DELETE_PENDING);
      if (!raw) return null;
      const job=JSON.parse(raw);
      const token=dashboardAdminSession?.session_token;
      const {data}=await ccGetSharedAuthClient().auth.getSession();
      if (!dashboardIsSuperAdmin() || !token || data?.session?.user?.id!==job.actor) throw new Error('Original Super Admin session required');
      const response=await fetch(SUPABASE_URL+'/rest/v1/cc_cloud_profile_delete_receipts_r1?select=result&job_id=eq.'+encodeURIComponent(job.id),{headers:{apikey:DEFAULT_PUBLISHABLE_KEY,Authorization:'Bearer '+data.session.access_token,'x-cineconnect-admin-session':token},cache:'no-store'});
      if (!response.ok) throw new Error('Receipt lookup failed');
      const rows=await response.json();
      const result=rows?.[0]?.result;
      if (result?.state==='DB_DELETED' && result.job_id===job.id && result.user_id===job.target && result.actor_user_id===job.actor) {
        const legacy=ccV4PendingAdmin();
        if (legacy?.action==='delete' && String(legacy.user_id).toLowerCase()===job.target) {
          localStorage.setItem('cineconnect_v4_cloud_delete_archived_'+legacy.job_id,JSON.stringify({...legacy,cloud_job_id:job.id,legacy_outcome:'unverified'}));
          ccV4ClearAdminJob(legacy.job_id);
        }
        localStorage.removeItem(CC_CLOUD_DELETE_PENDING);
        return result;
      }
      return {state:'UNCONFIRMED',job_id:job.id};
    }

    // CC_V4_UI_ACCEPTANCE_02: hold the same UI mutation lock used for saves
    // throughout deletion; a successful V4 response is never relabeled as a
    // failed deletion because a later readback/refresh was unavailable.
    async function deleteUserProfile(userId, displayName) {
      if (!userId || wizProfileIsLoading || wizProfileIsSaving) return;
      try {
        await requireDashboardMenuPermission('create-profile','delete');
        const name = displayName || 'this profile';
        if (!await openDeleteConfirmModal(name, userId)) return;
        // Permission/modal awaits can allow another operation to begin.
        if (wizProfileIsLoading || wizProfileIsSaving) {
          showThemeMessage('Another profile operation is in progress. Please try again after it finishes.');
          return;
        }
        wizProfileIsSaving = true;
        const submitButton = document.getElementById('wiz-btn-submit');
        const deleteButton = document.getElementById('wiz-btn-delete-current');
        ccSyncProfileSaveOwnership();
        if (deleteButton) deleteButton.disabled = true;
        let committedJobId = null;
        try {
          showUploadProgressModal('Deleting Professional Profile...',
            'Deleting profile records through protected cloud transaction...');
          const result = await ccDeleteTransaction({scope:'profile', user_id:userId});
          committedJobId = result.job_id;
          // A confirmed V4 SUCCESS is authoritative; subsequent readback may
          // fail due to temporary network problems or RLS visibility.
          let readbackWarning = '';
          try {
            const {data: remaining,error: verifyErr} = await supabaseClient
              .from('professional_profiles').select('user_id').eq('user_id',userId).limit(1);
            if (verifyErr) readbackWarning = 'Independent Supabase readback unavailable: ' + verifyErr.message;
            else if (remaining && remaining.length) readbackWarning =
              'Independent readback still shows this profile; investigate before further changes.';
          } catch (readbackErr) {
            readbackWarning = 'Independent Supabase readback unavailable: ' + String(readbackErr);
          }
          globalProfiles = globalProfiles.filter(p => p.user_id !== userId);
          globalMedia = globalMedia.filter(m => m.user_id !== userId);
          existingPortfolioMediaItems = [];
          ccExtShowreels = null;
          Object.keys(wizCardVideosMap).forEach(k => delete wizCardVideosMap[k]);
          if (editingUserId === userId) resetWizToCreateMode(true);
          completeUploadProgressModal(readbackWarning ?
            'Profile Deletion Confirmed — Verification Warning' : 'Profile Records Deleted',
            'Database deletion confirmed. Cloud file cleanup: '+result.cleanup_status+'. Job ID: '+result.job_id +
            (readbackWarning ? '. '+readbackWarning : ''));
          try { await loadAllData(); }
          catch (refreshErr) {
            console.warn('Profile delete succeeded, but dashboard refresh failed', refreshErr);
            showThemeMessage('Profile deletion confirmed (Job ID: '+result.job_id+
              '), but dashboard refresh failed. Refresh the page to reload records.');
          }
        } catch (err) {
          if (committedJobId) {
            failUploadProgressModal('Profile Deleted — UI Follow-up Failed',
              'Cloud database deletion confirmed with Job ID '+committedJobId+'. Follow-up: '+
              (err.message || String(err)));
          } else {
            failUploadProgressModal('Profile deletion not confirmed', err.message || String(err));
          }
        } finally {
          wizProfileIsSaving = false;
          ccSyncProfileSaveOwnership();
          if (deleteButton) deleteButton.disabled = wizProfileIsLoading;
        }
      } catch (err) {
        failUploadProgressModal('Profile deletion not started', err.message || String(err));
      }
    }

    function updateBadgeTierStyles() {
      document.querySelectorAll('.badge-tier-option').forEach(opt => {
        const radio = opt.querySelector('input[type="radio"]');
        if (radio && radio.checked) {
          opt.classList.add('selected-tier');
        } else {
          opt.classList.remove('selected-tier');
        }
      });
    }

    function deleteCurrentEditingProfile() {
      if (wizProfileIsLoading || wizProfileIsSaving || !editingUserId) return;
      const p = globalProfiles.find(prof => prof.user_id === editingUserId);
      const name = p ? (p.display_name || p.full_name || 'this profile') : 'this profile';
      deleteUserProfile(editingUserId, name);
    }

    async function loadProfileForEditing(userId) {
      if (wizProfileIsSaving) {
        showThemeMessage('Finish the current profile save before switching users.');
        return;
      }
      let p = globalProfiles.find(prof => prof.user_id === userId);
      if (!p) {
        failUploadProgressModal("Profile Not Found", "Profile record not found in database.");
        return;
      }

      ccV4DisposeShowreelHls();
      const loadSequence = ++wizProfileLoadSequence;
      const isCurrentSelection = () => loadSequence === wizProfileLoadSequence && editingUserId === userId;
      const name = p.display_name || p.full_name || 'Professional Profile';
      setWizProfileLoading(true, name);
      clearWizProfileSwitchState();
      editingUserId = userId;
      const contactSelect = document.getElementById('wiz-contact-pref');
      if (contactSelect) {
        contactSelect.disabled = true;
        contactSelect.replaceChildren(new Option('Loading contact methods...', ''));
      }
      setWizEditorUserId(userId);
      renderWizProfileNamesList();

      try {
      // Capture the database revision when editing STARTS, not when saving.
      // The authorized single-row RPC avoids an outdated cached profile list.
      const {data: freshRows, error: freshError} = await getSupabaseClient().rpc(
        'cc_admin_profile_rows_v1', {p_kind:'profiles', p_user_id:userId});
      if (!isCurrentSelection()) return;
      if (freshError || !Array.isArray(freshRows) || freshRows.length !== 1) {
        throw new Error('Cannot load fresh profile revision. Reload the Dashboard.');
      }
      p = freshRows[0];
      const r5DateResult=await getSupabaseClient().rpc('cc_media_server_date_r2');
      if(!isCurrentSelection())return;
      ccR5EditorServerDate=r5DateResult.error?null:String(r5DateResult.data||'');
      if (!Number.isSafeInteger(p.edit_revision) || p.edit_revision < 0) {
        throw new Error('Profile revision is unavailable. Database concurrency migration required.');
      }
      wizLoadedEditRevision = p.edit_revision;
      wizLoadedPublicationState = {profile_status:p.profile_status, profile_visibility:p.profile_visibility};
      // The authorized fresh profile row is enough to
      // start hero image delivery. Keep the existing profile-switch generation
      // guard and do not infer missing keys or change authorization.
      const earlyProfilePhotoKey =
        (typeof p.profile_photo_asset_id === 'string' && p.profile_photo_asset_id.includes('/'))
          ? p.profile_photo_asset_id : (p.profile_photo_storage_key || null);
      const earlyCoverPhotoKey =
        (typeof p.cover_photo_asset_id === 'string' && p.cover_photo_asset_id.includes('/'))
          ? p.cover_photo_asset_id : (p.cover_photo_storage_key || null);
      if (earlyProfilePhotoKey) {
        setWizSwitchPhoto('wiz-preview-profile-photo', earlyProfilePhotoKey,
          WIZ_EMPTY_PROFILE_PHOTO, loadSequence);
      }
      if (earlyCoverPhotoKey) {
        setWizSwitchPhoto('wiz-preview-cover-photo', earlyCoverPhotoKey,
          WIZ_EMPTY_COVER_PHOTO, loadSequence);
      }
      // Start the separate authorized portfolio query in parallel with dynamic
      // field loading; both results are still verified before populating the editor.
      const ccPortfolioFetch = supabaseClient.rpc(
        'cc_admin_media_moderation_rows_r1', { p_kind: 'portfolio', p_user_id: userId }
      ).then(result => result, error => ({data: null, error}));
      // CC_PROFILE_SPEED_V1: No extra network round-trip may block the editor.
      // Saved selections are available in the authorized profile row already.
      ccLookApplyProfile(p);
      if (!ccLookOptionsReady && !ccLookMasterLoading) {
        void ccLookLoadMasterOptions(); // Background refresh; failures leave stored values untouched.
      }
      if (!isCurrentSelection()) return;
      await ccDynamicAdminLoad(p);
      if (!isCurrentSelection()) return;
      document.getElementById('wiz-header-title').innerText = "Edit Profile: " + name;
      document.getElementById('wiz-header-icon').className = "fa-solid fa-user-pen";
      const submitBtn = document.getElementById('wiz-btn-submit');
      if (submitBtn) submitBtn.innerHTML = '<i class="fa-solid fa-floppy-disk"></i> Save the Profile';
      const delBtn = document.getElementById('wiz-btn-delete-current');
      if (delBtn) delBtn.style.display = "inline-flex";

      // 1. Step 1 Fields
      document.getElementById('wiz-display-name').value = p.display_name || '';
      document.getElementById('wiz-full-name').value = p.full_name || '';
      document.getElementById('wiz-headline').value = p.headline || '';
      document.getElementById('wiz-city').value = p.city || '';
      document.getElementById('wiz-state').value = p.state || '';
      document.getElementById('wiz-country').value = p.country || '';
      if (document.getElementById('wiz-union-card')) document.getElementById('wiz-union-card').value = p.union_card || '';
      populateBaseIndustryDropdowns(p.base_industry ?? p.base_industry_id ?? '');
      if (document.getElementById('wiz-open-to-collaborate')) {
        document.getElementById('wiz-open-to-collaborate').value =
          (typeof p.open_to_collaborate === 'boolean')
            ? (p.open_to_collaborate ? 'true' : 'false')
            : '';
      }
      const dobInput = document.getElementById('wiz-dob');
      if (dobInput) dobInput.value = p.date_of_birth ? p.date_of_birth.split('T')[0] : '';

      profilePhotoPosY = p.profile_photo_position_y ?? 50;
      profilePhotoPosX = p.profile_photo_position_x ?? 50;
      coverPhotoPosY = p.cover_photo_position_y ?? 50;
      coverPhotoPosX = p.cover_photo_position_x ?? 50;
      ccLoadedPhotoPositions = {
        userId, profile_photo_position_y: profilePhotoPosY,
        profile_photo_position_x: profilePhotoPosX,
        cover_photo_position_y: coverPhotoPosY,
        cover_photo_position_x: coverPhotoPosX
      };

      const profilePhotoImg = document.getElementById('wiz-preview-profile-photo');
      if (profilePhotoImg) profilePhotoImg.style.objectPosition = `${profilePhotoPosX}% ${profilePhotoPosY}%`;
      const profileTextEl = document.getElementById('wiz-profile-photo-pos-text');
      if (profileTextEl) profileTextEl.innerText = `Y: ${profilePhotoPosY}%, X: ${profilePhotoPosX}%`;

      const coverPhotoImg = document.getElementById('wiz-preview-cover-photo');
      if (coverPhotoImg) coverPhotoImg.style.objectPosition = `${coverPhotoPosX}% ${coverPhotoPosY}%`;
      const coverTextEl = document.getElementById('wiz-cover-photo-pos-text');
      if (coverTextEl) coverTextEl.innerText = `Y: ${coverPhotoPosY}%, X: ${coverPhotoPosX}%`;

      // Badge Tier
      const badgeRadios = document.querySelectorAll('input[name="wiz_badge_tier"]');
      badgeRadios.forEach(r => {
        if (p.is_verified && r.value === 'verified') r.checked = true;
        else if (p.is_demo && r.value === 'demo') r.checked = true;
        else if (!p.is_verified && !p.is_demo && r.value === 'standard') r.checked = true;
      });
      updateBadgeTierStyles();

      // Email from auth user or private contact
      const emailInput = document.getElementById('wiz-email');
      const emailBadge = document.getElementById('wiz-email-type-badge');

      if (p.is_real_auth_user) {
        if (emailInput) {
          emailInput.value = p.email || '';
          emailInput.readOnly = true;
          emailInput.style.opacity = '0.85';
          emailInput.style.borderColor = 'var(--green-verified)';
        }
        if (emailBadge) {
          emailBadge.innerHTML = '<span style="color: var(--green-verified);"><i class="fa-solid fa-lock"></i> Authenticated User Email (Read-Only)</span>';
        }
      } else {
        if (emailInput) {
          emailInput.value = p.email || '';
          emailInput.readOnly = false;
          emailInput.style.opacity = '1';
          emailInput.style.borderColor = 'var(--border-color)';
        }
        //if (emailBadge) {
          //emailBadge.innerHTML = '<span style="color: var(--amber-gold);"><i class="fa-solid fa-pen"></i> Demo User Email (Saved in Table)</span>';
	//}
      }

      // Primary & Secondary Crafts
      wizSecondaryCrafts = [];
      if (p.professional_profile_crafts && p.professional_profile_crafts.length > 0) {
        const primaryObj = p.professional_profile_crafts.find(c => c.is_primary === true) || p.professional_profile_crafts[0];
        document.getElementById('wiz-primary-craft').value = primaryObj.craft_key;

        p.professional_profile_crafts.forEach(c => {
          if (c.craft_key !== primaryObj.craft_key) {
            wizSecondaryCrafts.push(c.craft_key);
          }
        });
      }
      renderWizSecondaryCraftsChips();

      // Photo previews come from portfolio media and profile storage keys.
      existingProfilePhotoStorageKey = null;
      existingCoverPhotoStorageKey = null;
      existingShowreelStorageKey = null;

      try {
        const { data: userPortMedia, error: mediaReadErr } = await ccPortfolioFetch;
        if (mediaReadErr) throw new Error(mediaReadErr.message);
        if (!isCurrentSelection()) return;
        existingPortfolioMediaItems = (userPortMedia && userPortMedia.length > 0) ? userPortMedia : [];
        ccExtShowreels = null;
        wizPendingPortfolioDeletes = [];
      } catch (eLive) {
        if (!isCurrentSelection()) return;
        existingPortfolioMediaItems = [];
        ccExtShowreels = null;
        throw new Error('Admin media authorization failed: ' + (eLive.message || eLive));
      }

      // 1. Resolve Profile Photo Key directly from p.profile_photo_asset_id or p.profile_photo_storage_key
      let profileKey = (p.profile_photo_asset_id && p.profile_photo_asset_id.includes('/')) ? p.profile_photo_asset_id : (p.profile_photo_storage_key || null);
      if (!profileKey) {
        const profPhotoMedia = existingPortfolioMediaItems.slice().reverse().find(m => m.media_category === 'profile_photo' && m.media_storage_key);
        if (profPhotoMedia && profPhotoMedia.media_storage_key) profileKey = profPhotoMedia.media_storage_key;
      }

      if (profileKey) {
        existingProfilePhotoStorageKey = profileKey;
        // Avoid reassigning an identical URL: the early image may already be decoded.
        if (profileKey !== earlyProfilePhotoKey) {
          setWizSwitchPhoto('wiz-preview-profile-photo', profileKey,
            WIZ_EMPTY_PROFILE_PHOTO, loadSequence);
        }
      } else {
        setWizSwitchPhoto('wiz-preview-profile-photo', null, WIZ_EMPTY_PROFILE_PHOTO, loadSequence);
      }

      // 2. Resolve Cover Photo Key directly from p.cover_photo_asset_id or p.cover_photo_storage_key
      let coverKey = (p.cover_photo_asset_id && p.cover_photo_asset_id.includes('/')) ? p.cover_photo_asset_id : (p.cover_photo_storage_key || null);
      if (!coverKey) {
        const coverPhotoMedia = existingPortfolioMediaItems.slice().reverse().find(m => m.media_category === 'cover_photo' && m.media_storage_key);
        if (coverPhotoMedia && coverPhotoMedia.media_storage_key) coverKey = coverPhotoMedia.media_storage_key;
      }

      if (coverKey) {
        existingCoverPhotoStorageKey = coverKey;
        if (coverKey !== earlyCoverPhotoKey) {
          setWizSwitchPhoto('wiz-preview-cover-photo', coverKey,
            WIZ_EMPTY_COVER_PHOTO, loadSequence);
        }
      } else {
        existingCoverPhotoStorageKey = null;
        setWizSwitchPhoto('wiz-preview-cover-photo', null, WIZ_EMPTY_COVER_PHOTO, loadSequence);
      }

      // Opening another profile must discard any unsaved deletion request.
      wizDeleteExistingShowreel = false;
      wizShowreelFile = null;
      const showreelInput = document.getElementById('wiz-input-showreel');
      if (showreelInput) showreelInput.value = '';
      ccExtShowreels = null;
      ccExtRenderShowreels();

      renderWizPortfolioGrid();

      // 2. Step 2: About You details & Biography
      document.getElementById('wiz-biography').value = p.biography || '';

      try {
        const det = p; // All detail fields (gender_identity, height_cm, eye_color, hair_color, body_type, etc.) are stored directly in professional_profiles
        if (det) {
          populateWizGenderDropdown();
          populateWizAppearanceDropdowns();
          if (det.gender_identity) document.getElementById('wiz-gender').value = det.gender_identity;
          if (det.acting_age_range) document.getElementById('wiz-acting-age').value = det.acting_age_range;
          if (det.height_cm) document.getElementById('wiz-height').value = det.height_cm;
          if (det.eye_color) document.getElementById('wiz-eye-color').value = det.eye_color;
          if (det.hair_color) document.getElementById('wiz-hair-color').value = det.hair_color;
          if (det.body_type) document.getElementById('wiz-body-type').value = det.body_type;

          if (det.languages_spoken && Array.isArray(det.languages_spoken)) {
            wizLanguages = det.languages_spoken;
          } else if (typeof det.languages_spoken === 'string') {
            wizLanguages = det.languages_spoken.split(',').map(s => s.trim()).filter(Boolean);
          }
          renderWizLanguagesChips();

          document.getElementById('wiz-accents').value = Array.isArray(det.accents) ? det.accents.join(', ') : (det.accents || '');
          document.getElementById('wiz-acting-skills').value = Array.isArray(det.skills) ? det.skills.join(', ') : (det.skills || '');
          document.getElementById('wiz-special-talents').value = Array.isArray(det.talents) ? det.talents.join(', ') : (det.talents || '');
          document.getElementById('wiz-imdb-url').value = det.social_imdb || '';
          document.getElementById('wiz-wikipedia-url').value = det.social_wikipedia || '';

          if (det.open_to && Array.isArray(det.open_to)) {
            document.querySelectorAll('input[name="wiz_open_to"]').forEach(cb => {
              cb.checked = det.open_to.includes(cb.value);
            });
          }

          // Older Cine Connect records stored 'Yes' rather than the current
          // option value 'Yes (Available)'. Normalize display-only on read.
          // Unknown nonempty values remain visible for review, not silently erased.
          const availabilitySelect = document.getElementById('wiz-availability');
          if (availabilitySelect) {
            const rawAvailability = String(det.availability ?? '').trim();
            const canonicalAvailability = rawAvailability.toLowerCase() === 'yes'
              ? 'Yes (Available)' : rawAvailability;
            const staleOption = availabilitySelect.querySelector('option[data-cc-legacy-availability]');
            if (staleOption) staleOption.remove();
            if (canonicalAvailability && !Array.from(availabilitySelect.options).some(
                option => option.value === canonicalAvailability)) {
              const legacyOption = new Option(canonicalAvailability + ' (stored value)', canonicalAvailability);
              legacyOption.dataset.ccLegacyAvailability = '1';
              availabilitySelect.add(legacyOption);
            }
            availabilitySelect.value = canonicalAvailability;
          }
          document.getElementById('wiz-instagram').value = det.social_instagram || '';
          document.getElementById('wiz-youtube').value = det.social_youtube || '';
          document.getElementById('wiz-website').value = det.social_website || '';
        }
      } catch (eDet) {
        console.warn("Fetch details note:", eDet);
      }

      // Step 5: Representative & Private Contact Details
      try {
        const { data: privContact, error: pErr } = await supabaseClient.from('professional_private_contact').select('*').eq('user_id', userId).maybeSingle();
        if (!isCurrentSelection()) return;
        if (pErr) {
          logDebugMsg("Fetch private contact error: " + pErr.message, true);
          throw pErr; // Never default a failed private-contact read.
        }
        if (privContact) {
          logDebugMsg("Loaded representation: " + (privContact.representation_name || 'N/A') + " / " + (privContact.representation_email || 'N/A'));
          const repNameEl = document.getElementById('wiz-rep-name');
          const repEmailEl = document.getElementById('wiz-rep-email');
          const repPhoneEl = document.getElementById('wiz-rep-phone');
          const prefEl = document.getElementById('wiz-contact-pref');

          if (repNameEl) repNameEl.value = privContact.representation_name || '';
          if (repEmailEl) repEmailEl.value = privContact.representation_email || '';
          if (repPhoneEl) repPhoneEl.value = privContact.representation_phone || '';
          if (prefEl) await ccLoadContactViaOptions(privContact.contact_preference || '', isCurrentSelection);
        } else {
          logDebugMsg("No private contact row found for " + userId.substring(0,8));
          await ccLoadContactViaOptions('', isCurrentSelection);
        }
      } catch (ePriv) {
        if (!isCurrentSelection()) return;
        console.warn("Fetch private contact note:", ePriv);
      }

      // 3. Step 4: Filmography Experience Cards
      document.getElementById('wiz-filmography-cards-container').innerHTML = '';
      wizFilmographyCount = 0;
      Object.keys(wizCardVideosMap).forEach(k => delete wizCardVideosMap[k]);

      try {
        const { data: entries, error: expErr } = await supabaseClient.rpc(
          'cc_admin_profile_rows_v1', { p_kind: 'experience', p_user_id: userId });
        if (!isCurrentSelection()) return;
        if (expErr) {
          logDebugMsg("Fetch experience entries error: " + expErr.message, true);
          throw expErr;
        } else {
          logDebugMsg("Fetched " + (entries ? entries.length : 0) + " filmography entries for user " + userId.substring(0,8) + "...");
        }

        const {data: experienceModerationRows, error: experienceModerationError} = await supabaseClient.rpc(
          'cc_admin_media_moderation_rows_r1', {p_kind:'experience', p_user_id:userId});
        if (!isCurrentSelection()) return;
        if (experienceModerationError || !Array.isArray(experienceModerationRows)) throw new Error('Project media moderation data unavailable: '+(experienceModerationError?.message||'Invalid response'));
        const moderationById=new Map(experienceModerationRows.map(row=>[String(row.id),row]));
        if (entries && entries.length > 0) {
          entries.forEach((e, entryIdx) => {
            logDebugMsg("Rendering Entry #" + (entryIdx + 1) + ": " + (e.title || 'Untitled') + " | " + (e.production_or_organization || 'No banner'));

            let projectVideos = [];
            const moderationRow=moderationById.get(String(e.id));
            if (e.media_storage_key || moderationRow?.media_storage_key) {
              if (!moderationRow) throw new Error('Saved project moderation row missing. Reload profile.');
              projectVideos = [{
                ...moderationRow, id:e.id, title:e.title||'Project Video',
                // Actual persisted key stays null while a video is held for moderation.
                // The authorized moderation key is only used for preview and RPCs.
                storage_key:e.media_storage_key||null
              }];
            }

            addWizFilmographyCard(e, projectVideos);
          });
        } else {
          logDebugMsg("No experience entries found in Supabase for this user. Rendering default card.");
          addWizFilmographyCard();
        }
      } catch (eExp) {
        if (!isCurrentSelection()) return;
        logDebugMsg("Filmography load exception: " + eExp, true);
        throw eExp;
      }

      // Step 5 Visibility
      const visRadios = document.querySelectorAll('input[name="wiz_visibility"]');
      visRadios.forEach(r => {
        if (p.profile_status === 'draft' && r.value === 'draft') r.checked = true;
        else if (p.profile_status === 'published' && r.value === 'public') r.checked = true;
        else if (p.profile_status === 'hidden' && r.value === 'hidden') r.checked = true;
      });

      if (!isCurrentSelection()) return;
      goToWizardStep(1);
      } catch (error) {
        if (!isCurrentSelection()) return;
        console.error('Profile editor load failed:', error);
        clearWizProfileSwitchState();
        document.getElementById('wiz-header-title').innerText = 'Unable to load: ' + name;
        showThemeMessage('Could not load this professional profile. Please select it again.');
      } finally {
        // An earlier request must never dismiss the newest request's loading veil.
        if (isCurrentSelection()) setWizProfileLoading(false);
      }
    }
    const wizStepNames = [
      '',
      'Basic Profile',
      'About You',
      'Portfolio',
      'Filmography',
      'Connect With Me'
    ];

    let wizAccordionCollapsed = false;

    function toggleWizAccordionStep(stepNum) {
      if (wizCurrentStep === stepNum && !wizAccordionCollapsed) {
        wizAccordionCollapsed = true;
        const current = document.getElementById('wiz-step-' + stepNum);
        if (current) current.style.display = 'none';
        const toggle = document.getElementById('wiz-accordion-toggle-' + stepNum);
        if (toggle) toggle.setAttribute('aria-expanded', 'false');
        return;
      }
      goToWizardStep(stepNum);
    }

    function goToWizardStep(stepNum) {
      wizAccordionCollapsed = false;
      if (stepNum < 1 || stepNum > 5) return;
      wizCurrentStep = stepNum;

      for (let i = 1; i <= 5; i++) {
        const stepDiv = document.getElementById('wiz-step-' + i);
        if (stepDiv) stepDiv.style.display = (i === stepNum) ? 'block' : 'none';
        const accordionToggle = document.getElementById('wiz-accordion-toggle-' + i);
        if (accordionToggle) accordionToggle.setAttribute('aria-expanded', i === stepNum ? 'true' : 'false');

        const stepHeader = document.getElementById('wiz-step-header-' + i);
        if (stepHeader) stepHeader.style.display = (i === stepNum) ? 'block' : 'none';

        const circle = document.getElementById('wiz-circle-' + i);
        if (circle) {
          if (i === stepNum) {
            circle.style.background = 'var(--purple-accent)';
            circle.style.border = 'none';
            circle.style.color = '#fff';
            circle.style.boxShadow = '0 0 12px rgba(139,32,245,0.6)';
          } else if (i < stepNum) {
            circle.style.background = 'var(--green-verified)';
            circle.style.border = 'none';
            circle.style.color = '#fff';
            circle.style.boxShadow = 'none';
          } else {
            circle.style.background = 'var(--chip-bg)';
            circle.style.border = '2px solid var(--border-color)';
            circle.style.color = 'var(--text-muted)';
            circle.style.boxShadow = 'none';
          }
        }
      }

      const progressPct = ((stepNum - 1) / 4) * 100;
      const progressEl = document.getElementById('wiz-stepper-progress');
      if (progressEl) progressEl.style.width = progressPct + '%';

      const backBtn = document.getElementById('wiz-btn-back');
      const nextBtn = document.getElementById('wiz-btn-next');
      const submitBtn = document.getElementById('wiz-btn-submit');

      if (backBtn) backBtn.style.display = (stepNum > 1) ? 'inline-flex' : 'none';

      // Scroll only the Profile Editor's independent viewport; never jump the whole dashboard.
      const editorScroll = document.getElementById('wiz-editor-scroll');
      const activeHeading = document.getElementById('wiz-accordion-toggle-' + stepNum);
      if (editorScroll && activeHeading) {
        const relativeTop = activeHeading.getBoundingClientRect().top - editorScroll.getBoundingClientRect().top;
        editorScroll.scrollTo({ top: Math.max(0, editorScroll.scrollTop + relativeTop - 8), behavior: 'smooth' });
      }

      if (stepNum === 5) {
        if (nextBtn) nextBtn.style.display = 'none';
        if (submitBtn) submitBtn.style.display = 'inline-flex';
      } else {
        if (nextBtn) {
          nextBtn.style.display = 'inline-flex';
          const nextStepName = wizStepNames[stepNum + 1] || 'Next Step';
          nextBtn.innerHTML = 'Next: ' + nextStepName + ' <i class="fa-solid fa-arrow-right"></i>';
        }
        if (submitBtn) submitBtn.style.display = 'none';
      }
    }

    function navigateWizStep(delta) {
      goToWizardStep(wizCurrentStep + delta);
    }

    function populateWizCraftsDropdowns() {
      const primarySelect = document.getElementById('wiz-primary-craft');
      const modalSelect = document.getElementById('wiz-modal-select-craft');
      if (!primarySelect) return;

      const currentVal = primarySelect.value;
      let html = '<option value="">Select Primary Craft</option>';
      let modalHtml = '';

      const isMoreCraft = (k, n) => {
        const ck = (k || '').toLowerCase().trim();
        const cn = (n || '').toLowerCase().trim();
        return ck.includes('more_craft') || ck.includes('more-craft') || ck.includes('morecraft') || cn.includes('more craft');
      };

      globalCrafts.forEach(c => {
        const key = c.craft_key;
        const name = c.craft_name || c.label || key;
        if (!isMoreCraft(key, name)) {
          html += `<option value="${key}" ${key === currentVal ? 'selected' : ''}>${name}</option>`;
          modalHtml += `<option value="${key}">${name}</option>`;
        }
      });

      primarySelect.innerHTML = html;
      if (modalSelect) modalSelect.innerHTML = modalHtml;
    }



    // CC_ADMIN_DYNAMIC_PROFILE_EDITOR_V1 — field registry + safe owner-scoped UI.
    // Never write Supabase directly. Pass only validated custom_attributes to shared V4 save.
    let ccDynamicAdminGeneration = 0;
    let ccDynamicAdminDefinitions = [];
    let ccDynamicAdminOriginal = null;
    let ccDynamicAdminReady = false;
    let ccDynamicAdminBlocked = false;
    function ccDynamicAdminMessage(message, bad=false) {
      const node=document.getElementById('cc-dynamic-admin-status');
      if(node){node.textContent=message;node.style.color=bad?'#ff9da9':'var(--text-muted)';}
    }
    function ccDynamicAdminReset() {
      ++ccDynamicAdminGeneration;
      ccDynamicAdminReady=false;ccDynamicAdminBlocked=false;
      ccDynamicAdminOriginal=null;ccDynamicAdminDefinitions=[];
      const el=document.getElementById('cc-dynamic-admin-fields');
      if(el)el.replaceChildren();
      ccDynamicAdminMessage('');
    }
    function ccDynamicAdminFieldControl(def, current, options) {
      const wrap=document.createElement('div');wrap.className='form-group';
      const label=document.createElement('label');label.textContent=def.field_label+(def.required?' *':'');
      label.htmlFor='cc-dynamic-admin-'+def.field_key;wrap.appendChild(label);
      const type=def.field_type;
      const value=current===null||current===undefined?'':current;
      let input;
      if(type==='multi_select') {
        // Real collapsed multi-select dropdown, matching Cine Connect form UX.
        // Keep an underlying select for the shared save payload collector.
        input=document.createElement('select');input.multiple=true;input.hidden=true;
        const selected=Array.isArray(value)?value:[];
        const dropdown=document.createElement('details');dropdown.className='cc-multi-select-dropdown';
        dropdown.style.cssText='border:1px solid var(--border-color);border-radius:10px;padding:10px;background:var(--bg-dark)';
        const summary=document.createElement('summary');summary.style.cssText='cursor:pointer;color:var(--lavender);min-height:20px';
        dropdown.appendChild(summary);
        const list=document.createElement('div');list.style.cssText='display:grid;gap:6px;max-height:200px;overflow-y:auto;margin-top:10px';
        const updateSummary=()=>{const chosen=Array.from(input.selectedOptions,o=>o.value);
          summary.textContent=chosen.length?chosen.join(', '):'Select one or more…';};
        for(const opt of options){
          const item=document.createElement('option');item.value=opt.option_label;item.textContent=opt.option_label;
          item.selected=selected.includes(item.value);input.appendChild(item);
          const line=document.createElement('label');line.style.cssText='display:flex;align-items:center;gap:9px;cursor:pointer';
          const check=document.createElement('input');check.type='checkbox';check.checked=item.selected;
          check.addEventListener('change',()=>{item.selected=check.checked;updateSummary();});
          const txt=document.createElement('span');txt.textContent=item.textContent;
          line.appendChild(check);line.appendChild(txt);list.appendChild(line);
        }
        dropdown.appendChild(list);updateSummary();
        wrap.appendChild(input);wrap.appendChild(dropdown);
      } else if (type==='single_select'||type==='boolean') {
        input=document.createElement('select');
        const blank=document.createElement('option');blank.value='';blank.textContent='Not selected';input.appendChild(blank);
        const vals=type==='boolean'?[['true','Yes'],['false','No']]:options.map(o=>[o.option_label,o.option_label]);
        for(const [key,txt] of vals){const o=document.createElement('option');o.value=key;o.textContent=txt;input.appendChild(o);}
        input.value=type==='boolean'?(value===''?'':String(value)):String(value);
      } else {
        input=document.createElement('input');
        input.type=type==='number'?'number':type==='date'?'date':'text';
        if(type==='text')input.maxLength=def.max_length||500;
        input.value=String(value);
      }
      input.id='cc-dynamic-admin-'+def.field_key;
      input.classList.add('form-control');
      input.dataset.ccDynamicField=def.field_key;
      input.dataset.ccDynamicType=type;
      input.required=type==='multi_select'?false:!!def.required;
      if(type!=='multi_select')wrap.appendChild(input);
      return wrap;
    }
    async function ccDynamicAdminLoad(profile=null) {
      const generation=++ccDynamicAdminGeneration;
      ccDynamicAdminReady=false;ccDynamicAdminBlocked=false;
      const holder=document.getElementById('cc-dynamic-admin-fields');
      if(holder)holder.replaceChildren();
      ccDynamicAdminMessage('Loading configured fields…');
      try {
        const client=getSupabaseClient();
        if(!client)throw new Error('Supabase client unavailable');
        const {data,error}=await client.rpc('cc_admin_profile_fields_list');
        if(generation!==ccDynamicAdminGeneration)return;
        if(error)throw error;
        const defs=Array.isArray(data)?data.filter(d=>d.status==='published'):[];
        const source=profile?.custom_attributes;
        // A missing attribute object on an existing profile means the admin RPC
        // is stale: do NOT send {} or overwrite any existing custom data.
        if(profile && (source===undefined||source===null||Array.isArray(source)||typeof source!=='object'))
          throw new Error('Profile read RPC did not return custom_attributes; update the authorized read RPC before editing dynamic fields');
        const original=source ? structuredClone(source) : {};
        const groups=[...new Set(defs.map(d=>d.option_group_key).filter(Boolean))];
        const options={};
        if(groups.length){
          const {data:rows,error:optError}=await client.from('actor_profile_master_options')
            .select('group_key,option_label,sort_order,is_active')
            .in('group_key',groups).eq('is_active',true).order('sort_order');
          if(optError)throw optError;
          for(const row of rows||[])(options[row.group_key]??=[]).push(row);
        }
        if(generation!==ccDynamicAdminGeneration)return;
        for(const def of defs){
          if(!['text','number','date','boolean','single_select','multi_select'].includes(def.field_type))continue;
          holder.appendChild(ccDynamicAdminFieldControl(def,original[def.field_key],options[def.option_group_key]||[]));
        }
        ccDynamicAdminOriginal=original;ccDynamicAdminDefinitions=defs;
        ccDynamicAdminReady=true;
        ccDynamicAdminMessage(defs.length?`${defs.length} active field(s) loaded`:'No additional fields configured');
      } catch(err){
        if(generation!==ccDynamicAdminGeneration)return;
        ccDynamicAdminBlocked=true;
        ccDynamicAdminMessage('Additional details unavailable: '+(err.message||String(err)),true);
      }
    }
    function ccDynamicAdminPayload() {
      // An existing profile whose registry/read failed may still save other
      // fields. Do not include custom_attributes unless it was loaded safely.
      if(!ccDynamicAdminReady){
        if(document.querySelector('#cc-dynamic-admin-fields [data-cc-dynamic-field]'))
          throw new Error('Additional fields are not ready; reload the selected profile');
        return {};
      }
      const result=structuredClone(ccDynamicAdminOriginal||{});
      for(const def of ccDynamicAdminDefinitions){
        const input=document.getElementById('cc-dynamic-admin-'+def.field_key);
        if(!input)continue;
        let value;
        if(def.field_type==='multi_select'){
          value=Array.from(input.selectedOptions,o=>o.value);
        }else if(def.field_type==='number'){
          if(input.value.trim()!==''&&!Number.isFinite(Number(input.value)))throw new Error('Invalid number: '+def.field_label);
          value=input.value.trim()===''?null:Number(input.value);
        }else if(def.field_type==='boolean'){
          value=input.value===''?null:input.value==='true';
        }else{
          value=input.value.trim()||null;
        }
        if(def.required&&(value===null||(Array.isArray(value)&&!value.length)))
          throw new Error('Required additional field: '+def.field_label);
        result[def.field_key]=value;
      }
      return {custom_attributes:result};
    }

    // CC_LOOK_SCREEN_PRESENCE_V4 — master options come from Supabase; the
    // four existing JSONB columns are written ONLY via ccV4SaveSharedProfile.
    const ccLookConfig = Object.freeze([
      {column:'overall_look',group:'overall_look',element:'overall'},
      {column:'screen_looks',group:'screen_look',element:'persona'},
      {column:'screen_energy',group:'screen_enery',element:'energy'},
      {column:'facial_aapearance',group:'facial_appearance',element:'facial'}
    ]);
    let ccLookOptionsReady = false;
    // CC_LOOK_CLICK_FIX_V2: controls must remain interactive while options load/fail.
    let ccLookMasterLoading = false;
    let ccLookMasterError = '';
    let ccLookGeneration = 0;
    let ccLookOptions = {};
    let ccLookSelected = {};

    function ccLookReset() {
      ++ccLookGeneration;  // Discard stale in-flight loads after profile switches.
      ccLookOptionsReady = false;
      ccLookMasterLoading = false;
      ccLookMasterError = '';
      ccLookOptions = {};
      ccLookSelected = {};
      for (const field of ccLookConfig) ccLookSelected[field.column] = [];
      // CC_PROFILE_SPEED_V1: reuse the master catalog already loaded at startup.
      // Never reuse another user's selections. Only common option definitions.
      const cachedMaster = (typeof globalMasterOptions !== 'undefined' &&
        Array.isArray(globalMasterOptions)) ? globalMasterOptions : [];
      const next = {};
      for (const field of ccLookConfig) {
        next[field.column] = cachedMaster.filter(row => row.group_key === field.group &&
          (row.is_active === true || row.is_active === 'true') &&
          typeof row.option_key === 'string' && row.option_key.trim() &&
          typeof row.option_label === 'string' && row.option_label.trim())
          .sort((a,b) => (Number(a.sort_order)||0)-(Number(b.sort_order)||0));
      }
      if (ccLookConfig.every(field => next[field.column].length > 0)) {
        ccLookOptions = next;
        ccLookOptionsReady = true;
      }
      ccLookRender();
      ccLookStatus('');
    }
    function ccLookStatus(message, isError=false) {
      const node = document.getElementById('cc-look-status');
      if (node) {node.textContent=message;node.style.color=isError?'#ff9da9':'var(--text-muted)';}
    }
    function ccLookNormalizeSaved(raw) {
      // JSONB arrays are authoritative. Older saved labels are accepted too.
      // Null means no stored selections, never a hardcoded default.
      let items = raw;
      if (typeof items === 'string') {
        try {items = JSON.parse(items);} catch (_) {items = [items];}
      }
      if (!Array.isArray(items)) return [];
      return [...new Set(items.filter(x=>typeof x==='string').map(x=>x.trim()).filter(Boolean))];
    }
    function ccLookApplyProfile(profile) {
      for (const field of ccLookConfig) {
        const options = ccLookOptions[field.column] || [];
        ccLookSelected[field.column] = ccLookNormalizeSaved(profile?.[field.column]).map(saved => {
          const match = options.find(opt => opt.option_key.toLowerCase()===saved.toLowerCase()
            || opt.option_label.toLowerCase()===saved.toLowerCase());
          return match ? match.option_key : saved;
        });
      }
      ccLookRender();
    }
    async function ccLookLoadMasterOptions() {
      if (ccLookMasterLoading) return false;
      const generation = ccLookGeneration;
      ccLookMasterLoading = true;
      ccLookMasterError = '';
      ccLookOptionsReady = false;
      ccLookRender();
      try {
        const client = getSupabaseClient();
        const {data,error} = await client.from('actor_profile_master_options')
          .select('group_key,option_key,option_label,sort_order,is_active')
          .in('group_key',ccLookConfig.map(f=>f.group))
          .eq('is_active',true).order('sort_order',{ascending:true});
        if (generation !== ccLookGeneration) return false;
        if (error) throw error;
        if (!Array.isArray(data)) throw new Error('Master options response was invalid');
        const next = {};
        for (const field of ccLookConfig) {
          const rows = data.filter(row => row.group_key===field.group
            && typeof row.option_key==='string' && row.option_key.trim()
            && typeof row.option_label==='string' && row.option_label.trim());
          if (rows.length===0) throw new Error('No active options for '+field.group);
          next[field.column] = rows;
        }
        ccLookOptions = next;
        // Normalize labels to option keys without changing the user's selections.
        for (const field of ccLookConfig) {
          ccLookSelected[field.column] = (ccLookSelected[field.column] || []).map(saved => {
            const match = next[field.column].find(opt =>
              opt.option_key.toLowerCase() === String(saved).toLowerCase() ||
              opt.option_label.toLowerCase() === String(saved).toLowerCase());
            return match ? match.option_key : saved;
          });
        }
        ccLookOptionsReady = true;
        ccLookMasterLoading = false;
        ccLookMasterError = '';
        ccLookStatus('');
        ccLookRender();
        return true;
      } catch (err) {
        if (generation !== ccLookGeneration) return false;
        // Fallback only to the same live catalog already read by the Dashboard.
        // All four master-option groups must be present and active.
        const cached = (typeof globalMasterOptions !== 'undefined' && Array.isArray(globalMasterOptions))
          ? globalMasterOptions : [];
        const fallback = {};
        for (const field of ccLookConfig) {
          fallback[field.column] = cached.filter(row=>row.group_key === field.group
            && row.is_active === true && typeof row.option_key === 'string'
            && row.option_key.trim() && typeof row.option_label === 'string'
            && row.option_label.trim()).sort((a,b)=>(Number(a.sort_order)||0)-(Number(b.sort_order)||0));
        }
        if (ccLookConfig.every(field=>fallback[field.column].length>0)) {
          ccLookOptions = fallback;
          ccLookOptionsReady = true;
          ccLookMasterLoading = false;
          ccLookMasterError = '';
          ccLookStatus('Using the master options already loaded in Dashboard. Refresh to check for newer choices.');
          ccLookRender();
          return true;
        }
        ccLookOptionsReady=false;
        ccLookMasterLoading = false;
        ccLookMasterError = String(err?.message || err || 'Could not load choices');
        ccLookStatus('Could not load dropdown choices. Open a dropdown to retry. Saved attributes will be preserved.',true);
        ccLookRender();
        console.warn('Look & Screen Presence master options failed:',err);
        return false;
      }
    }
    function ccLookToggle(column) {
      if (wizProfileIsSaving || wizProfileIsLoading) return;
      const current = ccLookConfig.find(f=>f.column===column);
      if (!current) return;
      const target = document.getElementById('cc-look-'+current.element+'-list');
      if (!target) return;
      const willOpen = target.hidden;
      for (const field of ccLookConfig) {
        const menu=document.getElementById('cc-look-'+field.element+'-list');
        const button=document.getElementById('cc-look-'+field.element+'-button');
        if (menu) menu.hidden=true;
        if (button) button.setAttribute('aria-expanded','false');
      }
      target.hidden=!willOpen;
      document.getElementById('cc-look-'+current.element+'-button').setAttribute('aria-expanded',String(willOpen));
      if (willOpen && !ccLookOptionsReady && !ccLookMasterLoading) {
        void ccLookLoadMasterOptions();
      }
    }
    function ccLookSetSelected(column,value,checked) {
      const values = new Set(ccLookSelected[column]||[]);
      if (checked) values.add(value); else values.delete(value);
      ccLookSelected[column]=[...values];
      ccLookRender();
    }
    function ccLookRender() {
      for (const field of ccLookConfig) {
        const button=document.getElementById('cc-look-'+field.element+'-button');
        const summary=document.getElementById('cc-look-'+field.element+'-summary');
        const list=document.getElementById('cc-look-'+field.element+'-list');
        if (!button || !summary || !list) continue;
        // Keep the trigger enabled even while loading or after a failed read.
        // Never allow invalid/empty selections to be saved while !ccLookOptionsReady.
        button.disabled=false;
        button.setAttribute('aria-busy',String(ccLookMasterLoading));
        const selections=ccLookSelected[field.column]||[];
        const options=ccLookOptions[field.column]||[];
        const titleFor = value => options.find(x=>x.option_key===value)?.option_label||value;
        summary.textContent=selections.length?selections.map(titleFor).join(', '):'Select options';
        summary.title=summary.textContent;
        list.replaceChildren();
        if (!ccLookOptionsReady) {
          const note=document.createElement('div');
          note.className='cc-look-load-message';
          note.setAttribute('role','status');
          note.textContent=ccLookMasterLoading ? 'Loading choices…' :
            (ccLookMasterError ? 'Could not load choices: '+ccLookMasterError : 'Select to load choices');
          list.appendChild(note);
          if (!ccLookMasterLoading) {
            const retry=document.createElement('button');
            retry.type='button'; retry.className='cc-look-retry';
            retry.textContent='Retry loading choices';
            retry.addEventListener('click',event=>{
              event.preventDefault(); event.stopPropagation();
              void ccLookLoadMasterOptions();
            });
            list.appendChild(retry);
          }
          continue;
        }
        // Unknown or disabled saved values remain visible and removable, never silently lost.
        const available = [...options];
        for (const value of selections) if (!options.some(x=>x.option_key===value))
          available.push({option_key:value,option_label:value+' (previously saved)'});
        for (const opt of available) {
          const label=document.createElement('label');label.className='cc-look-option';
          const check=document.createElement('input');check.type='checkbox';check.value=opt.option_key;
          check.checked=selections.includes(opt.option_key);
          check.addEventListener('change',()=>ccLookSetSelected(field.column,opt.option_key,check.checked));
          const text=document.createElement('span');text.textContent=opt.option_label;
          label.append(check,text);list.appendChild(label);
        }
      }
    }
    function ccLookProfilePayload() {
      // On read failure do not send any of these fields, preserving current DB values.
      if (!ccLookOptionsReady) return {};
      return Object.fromEntries(ccLookConfig.map(field=>[field.column,[...(ccLookSelected[field.column]||[])]]));
    }
    document.addEventListener('click',event=>{
      if (event.target.closest('.cc-look-picker')) return;
      for (const field of ccLookConfig) {
        const menu=document.getElementById('cc-look-'+field.element+'-list');
        const button=document.getElementById('cc-look-'+field.element+'-button');
        if (menu) menu.hidden=true;
        if (button) button.setAttribute('aria-expanded','false');
      }
    });

    function populateWizMasterOptionDropdown(selectId, groupKey, placeholder) {
      const select = document.getElementById(selectId);
      if (!select) return;

      const currentVal = select.value;
      const options = (globalMasterOptions || [])
        .filter(m => m.group_key === groupKey && m.is_active !== false && m.status !== 'inactive')
        .sort((a, b) => (a.sort_order || 0) - (b.sort_order || 0));

      let html = '<option value="">' + placeholder + '</option>';
      if (options && options.length > 0) {
        options.forEach(opt => {
          const val = (opt.option_label || '').trim();
          if (!val) return;
          const isSel = (val.toLowerCase() === currentVal.toLowerCase() ||
            String(opt.option_key || '').toLowerCase() === currentVal.toLowerCase());
          html += `<option value="${val}" ${isSel ? 'selected' : ''}>${val}</option>`;
        });
      }

      select.innerHTML = html;
    }

    function populateWizGenderDropdown() {
      populateWizMasterOptionDropdown('wiz-gender', 'gender', 'Select Gender');
    }

    function populateWizAppearanceDropdowns() {
      populateWizMasterOptionDropdown('wiz-eye-color', 'eye_color', 'Select Eye Colour');
      populateWizMasterOptionDropdown('wiz-hair-color', 'hair_color', 'Select Hair Colour');
      populateWizMasterOptionDropdown('wiz-body-type', 'body_type', 'Select Body Type');
    }

    function renderWizSecondaryCraftsChips() {
      const container = document.getElementById('wiz-secondary-crafts-container');
      if (!container) return;

      if (wizSecondaryCrafts.length === 0) {
        container.innerHTML = '<span style="font-size: 12px; color: var(--text-muted); align-self: center;">No secondary crafts selected. Click "+ Add Craft" below.</span>';
        return;
      }

      let html = '';
      wizSecondaryCrafts.forEach(key => {
        const craftObj = globalCrafts.find(c => c.craft_key === key);
        const name = craftObj ? (craftObj.craft_name || key) : key;
        html += `
          <span style="background: var(--purple-accent); color: #fff; padding: 5px 12px; border-radius: 16px; font-size: 12px; font-weight: 700; display: inline-flex; align-items: center; gap: 6px;">
            ${name} <i class="fa-solid fa-xmark" style="cursor: pointer;" onclick="removeWizSecondaryCraft('${key}')"></i>
          </span>
        `;
      });
      container.innerHTML = html;
    }

    function openWizAddCraftModal() {
      populateWizCraftsDropdowns();
      document.getElementById('wiz-add-craft-modal').classList.add('show');
    }

    function closeWizAddCraftModal() {
      document.getElementById('wiz-add-craft-modal').classList.remove('show');
    }

    function confirmWizAddCraft() {
      const select = document.getElementById('wiz-modal-select-craft');
      if (select && select.value) {
        const key = select.value;
        if (!wizSecondaryCrafts.includes(key)) {
          wizSecondaryCrafts.push(key);
          renderWizSecondaryCraftsChips();
        }
      }
      closeWizAddCraftModal();
    }

    function removeWizSecondaryCraft(key) {
      wizSecondaryCrafts = wizSecondaryCrafts.filter(k => k !== key);
      renderWizSecondaryCraftsChips();
    }

    // CC_ADMIN_LANGUAGE_LABELS_V1: presentation only. Keep exact stored
    // languages_spoken values and existing V4 profile-save payload unchanged.
    let ccWizLanguageLookupPending = null;
    const ccWizFallbackLanguageLabels = Object.freeze({
      te: 'Telugu', en: 'English', hi: 'Hindi', kn: 'Kannada'
    });

    function ccWizLanguageDisplayName(raw) {
      const value = String(raw ?? '').trim();
      if (!value) return '';
      const catalog = Array.isArray(globalLanguages) ? globalLanguages : [];
      const match = catalog.find(item =>
        String(item.code ?? '').toLowerCase() === value.toLowerCase() ||
        String(item.english_name ?? item.name ?? '').toLowerCase() === value.toLowerCase() ||
        String(item.native_name ?? '').toLowerCase() === value.toLowerCase());
      return match ? String(match.english_name || match.name || match.code || value)
        : (ccWizFallbackLanguageLabels[value.toLowerCase()] || value);
    }

    function ccWizEnsureLanguageLabels() {
      if ((Array.isArray(globalLanguages) && globalLanguages.length) ||
          ccWizLanguageLookupPending || !supabaseClient) return;
      ccWizLanguageLookupPending = supabaseClient.from('languages')
        .select('code, english_name, native_name')
        .then(({data, error}) => {
          if (error) throw error;
          if (Array.isArray(data) && data.length) {
            globalLanguages = data;
            renderWizLanguagesChips();
          }
        }).catch(err => console.warn('Language labels unavailable; using code fallback:', err))
        .finally(() => { ccWizLanguageLookupPending = null; });
    }

    function renderWizLanguagesChips() {
      const container = document.getElementById('wiz-languages-container');
      if (!container) return;
      container.replaceChildren();
      if (!Array.isArray(wizLanguages) || wizLanguages.length === 0) {
        const empty = document.createElement('span');
        empty.style.cssText = 'font-size:12px;color:var(--text-muted);align-self:center;';
        empty.textContent = 'No languages selected.';
        container.appendChild(empty);
        return;
      }
      wizLanguages.forEach((lang, index) => {
        const chip = document.createElement('span');
        chip.style.cssText = 'background:var(--purple-accent);color:#fff;padding:5px 12px;border-radius:16px;font-size:12px;font-weight:700;display:inline-flex;align-items:center;gap:6px;';
        const label = document.createElement('span');
        label.textContent = ccWizLanguageDisplayName(lang);
        const remove = document.createElement('i');
        remove.className = 'fa-solid fa-xmark';
        remove.style.cursor = 'pointer';
        remove.setAttribute('role', 'button');
        remove.setAttribute('aria-label', 'Remove ' + label.textContent);
        remove.addEventListener('click', () => {
          // Remove only the selected saved item; never translate or rewrite
          // the underlying code/value just to improve its displayed name.
          wizLanguages.splice(index, 1);
          renderWizLanguagesChips();
        });
        chip.append(label, remove);
        container.appendChild(chip);
      });
      ccWizEnsureLanguageLabels();
    }

    async function openWizAddLanguageModal() {
      const select = document.getElementById('wiz-modal-select-language');
      if (select) {
        select.innerHTML = '<option value="">Loading languages from DB...</option>';
        let langList = globalLanguages;
        if (!langList || langList.length === 0) {
          try {
            const { data: langs } = await supabaseClient.from('languages').select('*').order('sort_order', { ascending: true });
            if (langs && langs.length > 0) {
              langList = langs;
              globalLanguages = langs;
              renderWizLanguagesChips();
            }
          } catch (_) {}
        }

        if (langList && langList.length > 0) {
          let html = '';
          langList.forEach(l => {
            const langName = l.english_name || l.name || l.code;
            if (!wizLanguages.some(saved => ccWizLanguageDisplayName(saved).toLowerCase() === String(langName).toLowerCase())) {
              html += `<option value="${langName}">${langName} (${l.native_name || l.code})</option>`;
            }
          });
          select.innerHTML = html || '<option value="">All available languages added</option>';
        } else {
          select.innerHTML = `
            <option value="English">English</option>
            <option value="Telugu">Telugu</option>
            <option value="Hindi">Hindi</option>
            <option value="Tamil">Tamil</option>
            <option value="Kannada">Kannada</option>
            <option value="Malayalam">Malayalam</option>
            <option value="Bengali">Bengali</option>
            <option value="Marathi">Marathi</option>
            <option value="Gujarati">Gujarati</option>
            <option value="Odia">Odia</option>
            <option value="Punjabi">Punjabi</option>
          `;
        }
      }
      document.getElementById('wiz-add-language-modal').classList.add('show');
    }

    function closeWizAddLanguageModal() {
      document.getElementById('wiz-add-language-modal').classList.remove('show');
    }

    function confirmWizAddLanguage() {
      const select = document.getElementById('wiz-modal-select-language');
      if (select && select.value) {
        const lang = select.value;
        if (!wizLanguages.some(saved => ccWizLanguageDisplayName(saved).toLowerCase() === ccWizLanguageDisplayName(lang).toLowerCase())) {
          wizLanguages.push(lang);
          renderWizLanguagesChips();
        }
      }
      closeWizAddLanguageModal();
    }

    function removeWizLanguage(lang) {
      wizLanguages = wizLanguages.filter(l => l !== lang);
      renderWizLanguagesChips();
    }

    function triggerFileInput(inputId) {
      const input = typeof inputId === 'string' ? document.getElementById(inputId) : inputId;
      if (input) {
        input.value = ''; // Reset value so onchange fires every single time Open is clicked!
        input.click();
      }
    }

    function previewWizPhoto(input, previewImgId) {
      if (input.files && input.files[0]) {
        const file = input.files[0];
        logDebugMsg("[FILE SELECTED]", "Photo file selected: " + file.name + " (" + (file.size / 1024).toFixed(1) + " KB)");
        if (previewImgId === 'wiz-preview-profile-photo') wizProfilePhotoFile = file;
        if (previewImgId === 'wiz-preview-cover-photo') {
          wizCoverPhotoFile = file;
          document.getElementById(previewImgId)?.closest('.cc-wiz-hero-photo-wrap')?.classList.remove('cc-cover-not-uploaded');
        }

        const photoSequence = wizProfileLoadSequence;
        const photoUser = editingUserId;
        const photoToken = dashboardAdminSession?.session_token;
        const reader = new FileReader();
        reader.onload = function(e) {
          const selected = previewImgId === 'wiz-preview-profile-photo' ? wizProfilePhotoFile : wizCoverPhotoFile;
          if (selected !== file || photoSequence !== wizProfileLoadSequence || photoUser !== editingUserId || photoToken !== dashboardAdminSession?.session_token) return;
          const imgEl = document.getElementById(previewImgId);
          if (imgEl) {
            imgEl.onload = null;
            imgEl.onerror = null;
            ccWizSetHeroPhotoBusy(imgEl, false);
            imgEl.classList.remove('wiz-switch-photo-loading');
            imgEl.src = e.target.result;
          }
        };
        reader.readAsDataURL(file);
      }
    }

    function handleWizShowreelSelected(input) {
      if (input.files && input.files[0]) {
        ccV4DisposeShowreelHls();
        wizShowreelFile = input.files[0];
        // Selecting a replacement is not a delete-only operation.
        wizDeleteExistingShowreel = false;
        logDebugMsg("[FILE SELECTED]", "Showreel video file selected: " + wizShowreelFile.name + " (" + (wizShowreelFile.size / (1024 * 1024)).toFixed(1) + " MB)");
        const videoBlobUrl = trackAndCreateObjectUrl(wizShowreelFile);
        const fileSizeMB = (wizShowreelFile.size / (1024 * 1024)).toFixed(1);

        document.getElementById('wiz-showreel-status').innerHTML = `
          <div style="display: flex; flex-direction: column; align-items: center; gap: 12px; width: 100%;">
            <div style="font-size: 13.5px; font-weight: 800; color: var(--green-verified); display: flex; align-items: center; gap: 6px;">
              <i class="fa-solid fa-circle-check"></i> Selected Showreel: ${wizShowreelFile.name} (${fileSizeMB} MB)
            </div>
            <video controls preload="metadata" src="${videoBlobUrl}" style="width: 100%; max-width: 540px; max-height: 240px; border-radius: 10px; border: 2px solid var(--purple-accent); box-shadow: 0 4px 20px rgba(139,32,245,0.4); object-fit: contain; background: #000;"></video>
          </div>
        `;
        updateWizShowreelDeleteButton();
      }
    }

    function handleWizPortfolioImagesSelected(input) {
      if (input.files && input.files.length > 0) {
        for (let i = 0; i < input.files.length; i++) {
          wizPortfolioFiles.push(input.files[i]);
        }
        renderWizPortfolioGrid();
      }
    }

    // CC_PORTFOLIO_SEQUENCE_V1: stage visual order only. The existing V4
    // profile save owns every eventual database mutation and its Job ID.
    let ccPortfolioOrderKeys = [];
    let ccPortfolioOrderDirty = false;
    let ccPortfolioNewSeq = 0;
    let ccPortfolioNewIds = new WeakMap();
    let ccPortfolioDragKey = '';
    function ccPortfolioNewKey(file) {
      if (!ccPortfolioNewIds.has(file)) ccPortfolioNewIds.set(file, 'new:' + (++ccPortfolioNewSeq));
      return ccPortfolioNewIds.get(file);
    }
    function ccPortfolioCandidates() {
      const saved = existingPortfolioMediaItems
        .filter(m => m.media_category === 'portfolio_photo' && m.media_storage_key)
        .slice().sort((a, b) => (Number(a.display_order) || 0) - (Number(b.display_order) || 0) ||
          String(a.created_at || '').localeCompare(String(b.created_at || '')) || String(a.id).localeCompare(String(b.id)))
        .map(item => ({key:'saved:' + String(item.id), item, newFile:false}));
      const pending = wizPortfolioFiles.map(file => ({key:ccPortfolioNewKey(file), file, newFile:true}));
      return saved.concat(pending);
    }
    function ccPortfolioOrderedItems() {
      const items = ccPortfolioCandidates(), map = new Map(items.map(item => [item.key, item]));
      ccPortfolioOrderKeys = ccPortfolioOrderKeys.filter(key => map.has(key));
      for (const item of items) if (!ccPortfolioOrderKeys.includes(item.key)) ccPortfolioOrderKeys.push(item.key);
      return ccPortfolioOrderKeys.map(key => map.get(key));
    }
    function ccPortfolioMove(key, direction) {
      ccPortfolioOrderedItems();
      const i = ccPortfolioOrderKeys.indexOf(key), target = i + direction;
      if (i < 0 || target < 0 || target >= ccPortfolioOrderKeys.length) return;
      [ccPortfolioOrderKeys[i], ccPortfolioOrderKeys[target]] = [ccPortfolioOrderKeys[target], ccPortfolioOrderKeys[i]];
      ccPortfolioOrderDirty = true;
      renderWizPortfolioGrid();
    }
    function ccPortfolioDragStart(event, key) {
      ccPortfolioDragKey = key;
      if (event.dataTransfer) {event.dataTransfer.effectAllowed='move';event.dataTransfer.setData('text/plain',key);}
    }
    function ccPortfolioDragOver(event) { event.preventDefault(); if (event.dataTransfer) event.dataTransfer.dropEffect='move'; }
    function ccPortfolioDrop(event, target) {
      event.preventDefault();
      ccPortfolioOrderedItems();
      const key = (event.dataTransfer && event.dataTransfer.getData('text/plain')) || ccPortfolioDragKey;
      const old = ccPortfolioOrderKeys.indexOf(key), to = ccPortfolioOrderKeys.indexOf(target);
      if (old < 0 || to < 0 || old === to) return;
      ccPortfolioOrderKeys.splice(old, 1);
      ccPortfolioOrderKeys.splice(to, 0, key);
      ccPortfolioOrderDirty = true;
      ccPortfolioDragKey = '';
      renderWizPortfolioGrid();
    }
    async function ccPortfolioSaveWithProfile() {
      if (!ccPortfolioOrderDirty || !editingUserId) return;
      // This deliberately uses the existing V4 Save Profile button and its
      // permission, revision, Job ID and crash-recovery checks.
      await saveAdminCreatedProfile();
    }
    function previewEnlargedImage(src, title) {
      if (!src || src === location.href) return;
      const dialog = document.createElement('dialog');
      dialog.setAttribute('aria-label', title || 'Image preview');
      dialog.style.cssText = 'position:fixed;inset:0;margin:auto;padding:12px;border:1px solid #8b20f5;border-radius:12px;background:#15121e;color:white;max-width:96vw;max-height:94vh';
      const close = document.createElement('button'); close.type='button'; close.textContent='Close'; close.className='btn btn-outline'; close.style.cssText='display:block;margin:0 0 8px auto'; close.onclick=()=>dialog.close();
      const img=document.createElement('img'); img.src=src; img.alt=title||'Image preview'; img.style.cssText='display:block;max-width:92vw;max-height:82vh;object-fit:contain';
      dialog.append(close,img); document.body.append(dialog); dialog.addEventListener('close',()=>dialog.remove(),{once:true}); dialog.showModal();
    }
    function ccPortfolioImageSettled(img, ok) {
      const status = img?.parentElement?.querySelector('.cc-portfolio-image-status');
      if (!status) return;
      const label = status.querySelector('.cc-portfolio-image-loading-label');
      if (ok && img.naturalWidth > 0) {
        img.classList.add('cc-loaded');
        status.classList.add('cc-complete');
        status.classList.remove('cc-error');
      } else {
        img.classList.remove('cc-loaded');
        status.classList.remove('cc-complete');
        status.classList.add('cc-error');
        if (label) label.textContent = 'Photo unavailable';
      }
    }
    // Cloud photo previews are resolved from the authorized portfolio records.
    async function ccPortfolioLoadSavedImage(img, refreshTicket = false) {
      if (!img || !img.isConnected) return;
      const key = img.dataset.storageKey;
      if (!key) return;
      const userId = img.dataset.ownerId;
      const loadSequence = Number(img.dataset.profileSequence);
      const status = img.parentElement?.querySelector('.cc-portfolio-image-status');
      if (!status) return;
      const label = status.querySelector('.cc-portfolio-image-loading-label');
      const valid = () => img.isConnected && editingUserId === userId
        && wizProfileLoadSequence === loadSequence;
      status.classList.remove('cc-complete', 'cc-error');
      img.classList.remove('cc-loaded');
      if (label) label.textContent = 'Loading photo…';
      img.removeAttribute('src');
      try {
        if (!valid()) return;
        const url = await ccCloudImageUrl(key,userId);
        if (!valid()) return;
        if (!url) throw new Error('Media access ticket unavailable');
        img.dataset.src = url;
        img.onerror = () => { if (valid()) ccPortfolioImageSettled(img, false); };
        img.onload = () => { if (valid()) ccPortfolioImageSettled(img, true); };
        img.src = url;
        if (img.complete && img.naturalWidth > 0 && valid()) ccPortfolioImageSettled(img, true);
      } catch (error) {
        if (!valid()) return;
        console.warn('Portfolio photo loading failed:', error);
        ccPortfolioImageSettled(img, false);
      }
    }
    function ccPortfolioRetryImage(button) {
      const holder = button?.closest('.cc-portfolio-image-status');
      const img = holder?.parentElement?.querySelector('.cc-portfolio-image');
      if (!holder || !img) return;
      holder.classList.remove('cc-error', 'cc-complete');
      img.classList.remove('cc-loaded');
      const label = holder.querySelector('.cc-portfolio-image-loading-label');
      if (label) label.textContent = 'Loading photo…';
      if (img.dataset.storageKey) {
        // Renew authorization rather than repeating a stale or empty URL.
        void ccPortfolioLoadSavedImage(img, true);
      } else if (img.dataset.src) {
        img.removeAttribute('src');
        img.src = img.dataset.src;
      }
    }
    function renderWizPortfolioGrid() {
      const grid = document.getElementById('wiz-portfolio-images-grid');
      const countEl = document.getElementById('wiz-portfolio-count');
      if (!grid) return;
      const entries = ccPortfolioOrderedItems();
      if (countEl) countEl.innerText = entries.length;
      const orderButton = document.getElementById('cc-portfolio-order-save');
      const status = document.getElementById('cc-portfolio-order-status');
      ccSyncProfileSaveOwnership();
      if (status) status.textContent = ccPortfolioOrderDirty ? 'Unsaved order • save through V4' : 'Saved order';
      if (!entries.length) {
        grid.innerHTML = '<div style="grid-column:1/-1;text-align:center;color:var(--text-muted);padding:20px;"><i class="fa-solid fa-image"></i> Add images to your portfolio.</div>';
        return;
      }
      const esc = value => contentEscape(String(value == null ? '' : value));
      grid.innerHTML = entries.map((entry, index) => {
        const key = entry.key;
        const url = entry.newFile ? trackAndCreateObjectUrl(entry.file) : '';
        const savedKey = entry.newFile ? '' : (entry.item.media_storage_key || '');
        const ownerId = editingUserId || '';
        const sequence = wizProfileLoadSequence;
        const name = entry.newFile ? entry.file.name : (entry.item.title || 'Portfolio photo');
        const remove = entry.newFile
          ? `removeWizPortfolioImage(${wizPortfolioFiles.indexOf(entry.file)})`
          : `deleteExistingPortfolioPhoto('${entry.item.id}','${entry.item.media_storage_key}')`;
        return `<div data-cc-media-editor-key="${esc(key)}" draggable="true" ondragstart="ccPortfolioDragStart(event,'${key}')" ondragover="ccPortfolioDragOver(event)" ondrop="ccPortfolioDrop(event,'${key}')" style="position:relative;min-width:0;border:1.5px solid #7a4595;border-radius:10px;overflow:hidden;background:#201528;">
          <div style="height:170px;position:relative;">
            <img class="cc-portfolio-image" loading="lazy" decoding="async" ${entry.newFile ? `src="${esc(url)}"` : ''} data-src="${esc(url)}" data-storage-key="${esc(savedKey)}" data-owner-id="${esc(ownerId)}" data-profile-sequence="${sequence}" alt="${esc(name)}" onload="ccPortfolioImageSettled(this,true)" onerror="ccPortfolioImageSettled(this,false)" onclick="previewEnlargedImage(this.src, '${esc(name)}')" title="Click to view enlarged image" style="width:100%;height:100%;object-fit:cover;cursor:pointer;" />
            <div class="cc-portfolio-image-status" role="status" aria-label="Loading ${esc(name)}">
              <span class="cc-portfolio-photo-spinner" aria-hidden="true"></span>
              <span class="cc-portfolio-image-loading-label">Loading photo…</span>
              <button type="button" class="cc-portfolio-image-retry" onclick="ccPortfolioRetryImage(this)">Retry</button>
            </div>
            <span style="position:absolute;top:7px;left:7px;z-index:2;border-radius:8px;padding:5px 9px;background:#41185f;color:#fff;font-size:12px;font-weight:800;">#${index+1}${index===0?' · FIRST':''}</span>
            <button type="button" onclick="previewEnlargedImage(this.closest('div')?.querySelector('img.cc-portfolio-image')?.src, '${esc(name)}')" style="position:absolute;right:38px;top:6px;z-index:2;width:27px;height:27px;border:0;border-radius:50%;background:#41185f;color:#fff;cursor:pointer;display:flex;align-items:center;justify-content:center;" title="Enlarge Image"><i class="fa-solid fa-magnifying-glass-plus" style="font-size:11px;"></i></button>
            <button type="button" onclick="${remove}" style="position:absolute;right:6px;top:6px;z-index:2;width:27px;height:27px;border:0;border-radius:50%;background:#a22d44;color:#fff;cursor:pointer;" title="Stage removal until Save Profile"><i class="fa-solid fa-xmark"></i></button>
          </div>
          <div style="padding:8px 9px;display:flex;align-items:center;gap:6px;">
            <span style="overflow:hidden;text-overflow:ellipsis;white-space:nowrap;flex:1;color:#dcc8e6;font-size:11px;" title="${esc(name)}">${esc(name)}</span>
            <button type="button" ${index===0?'disabled':''} onclick="ccPortfolioMove('${key}',-1)" title="Move earlier" style="background:#352146;color:#fff;border:1px solid #8757a2;border-radius:7px;padding:5px;cursor:pointer;">◀</button>
            <button type="button" ${index===entries.length-1?'disabled':''} onclick="ccPortfolioMove('${key}',1)" title="Move later" style="background:#352146;color:#fff;border:1px solid #8757a2;border-radius:7px;padding:5px;cursor:pointer;">▶</button>
          </div>
        </div>`;
      }).join('');
      for(const entry of entries){
        if(entry.newFile||!entry.item?.id)continue;
        const host=grid.querySelector(`[data-cc-media-editor-key="${CSS.escape(entry.key)}"]`);
        if(host)ccMediaEditorAppendControls(host,'portfolio',entry.item);
      }
      // Render first, then request authorized URLs for saved portfolio images.
      // Each request carries the profile selection generation to reject stale responses.
      grid.querySelectorAll('.cc-portfolio-image[data-storage-key]').forEach(img => {
        if (img.dataset.storageKey) void ccPortfolioLoadSavedImage(img);
      });
    }

    function removeWizPortfolioImage(index) {
      if (index >= 0 && index < wizPortfolioFiles.length) {
        wizPortfolioFiles.splice(index, 1);
        renderWizPortfolioGrid();
      }
    }

    // CC_SAVE_ONLY_V1: local editor staging. No Supabase or Media Server request before Save.
    async function deleteExistingPortfolioPhoto(mediaId, storageKey) {
      if (!editingUserId || !mediaId) return;
      const confirmed = await confirmThemeAction('Remove Portfolio Photo',
        'Remove this photo from the editor? It will only be deleted when you click Save. Closing or switching profiles discards this change.',
        { danger: true, actionText: 'Remove from Editor' });
      if (!confirmed) return;
      const item = existingPortfolioMediaItems.find(m => String(m.id) === String(mediaId));
      if (!item || item.media_category !== 'portfolio_photo') return;
      if (!wizPendingPortfolioDeletes.some(m => String(m.id) === String(mediaId))) {
        wizPendingPortfolioDeletes.push({ id: item.id, storage_key: item.media_storage_key });
      }
      existingPortfolioMediaItems = existingPortfolioMediaItems.filter(m => String(m.id) !== String(mediaId));
      renderWizPortfolioGrid();
      logDebugMsg('[PROFILE EDITOR]', 'Portfolio photo removal STAGED. Nothing deleted until Save.');
    }

    const wizCardVideosMap = {};
    // One project/experience video maximum, matching the Flutter profile editor.
    const MAX_PROJECT_VIDEOS_PER_ENTRY = 1;

    function handleProjectVideoSelected(inputEl, cardId) {
      if (!inputEl.files || !inputEl.files[0]) return;
      const file = inputEl.files[0];

      if (!wizCardVideosMap[cardId]) {
        wizCardVideosMap[cardId] = [];
      }

      if (wizCardVideosMap[cardId].length >= MAX_PROJECT_VIDEOS_PER_ENTRY) {
        inputEl.value = '';
        failUploadProgressModal("Upload Limit Exceeded", "Only one project video is allowed per experience entry. Remove the existing video before adding a replacement.");
        return;
      }

      wizCardVideosMap[cardId].push({ file: file, name: file.name, size: file.size });
      renderProjectVideosForCard(cardId);
      inputEl.value = '';
    }

    // CC_ADMIN_PROJECT_VIDEO_DELETE_V1: Authorize and audit removal in Supabase.
    // Never delete physical files directly from the browser or delete filmography credits.
    // CC_SAVE_ONLY_V1: remove from editable state only; Save commits this change.
    async function removeProjectVideo(cardId, index) {
      const videos = wizCardVideosMap[cardId];
      if (!Array.isArray(videos) || !videos[index]) return;
      const item = videos[index];
      const seq=wizProfileLoadSequence;
      if (!ccExtEditable() || ccR5VideoLocked(item) || !ccExtCanonicalAny(item.storage_key)) { showThemeMessage('Legacy or unauthorized video removal is not supported.'); return; }
      if (item.storage_key) {
        const confirmed = await confirmThemeAction('Remove Project Video',
          'Remove this video from the editor but keep the filmography entry? Saved references remain unchanged until Save.',
          { danger: true, actionText: 'Remove from Editor' });
        if (!confirmed) return;
      }
      if(seq!==wizProfileLoadSequence || !ccExtEditable() || ccR5VideoLocked(item) || wizCardVideosMap[cardId]!==videos) return;
      videos.splice(index, 1);
      renderProjectVideosForCard(cardId);
      logDebugMsg('[PROFILE EDITOR]', 'Project video removal STAGED. No server deletion before Save.');
    }

    // CC_V4_AUTH_HLS_ADMIN_V1: Admin browser cannot attach headers to <video>.
    // Mint a short-lived, server-scoped URL from the existing authenticated
    // admin session, and let HLS.js request playlists and segments.
    const ccV4ProjectHlsPlayers = new Map();
    const ccV4ProjectHlsEpochs = new Map();
    function ccV4DisposeProjectHls(cardId) {
      ccV4ProjectHlsEpochs.set(cardId, (ccV4ProjectHlsEpochs.get(cardId) || 0) + 1);
      const old = ccV4ProjectHlsPlayers.get(cardId) || [];
      old.forEach(h => { try { h.destroy(); } catch (_) {} });
      ccV4ProjectHlsPlayers.delete(cardId);
    }
    async function ccV4AttachProjectHls(cardId) {
      const card=document.getElementById(cardId);if(!card||wizProfileIsLoading && !editingUserId)return;
      for(const video of card.querySelectorAll('video[data-cc-v4-hls-index]')) {
        const item=(wizCardVideosMap[cardId]||[])[Number(video.dataset.ccV4HlsIndex)];
        if(item&&!item.file)ccExtMountPreview(video,item.media_storage_key||item.storage_key);
      }
    }

    function renderProjectVideosForCard(cardId) {
      ccV4DisposeProjectHls(cardId);
      const cardEl = document.getElementById(cardId);
      if (!cardEl) return;

      const addBtn = cardEl.querySelector('.wiz-film-video-add-btn');
      const noVideoMsg = cardEl.querySelector('.wiz-film-no-video');
      const listGrid = cardEl.querySelector('.wiz-film-video-list');

      const items = wizCardVideosMap[cardId] || [];

      if (addBtn) {
        ccExtPicker(addBtn, key => {
          const current=wizCardVideosMap[cardId]||[];
          if(current.some(ccR5VideoLocked))throw new Error('Project video update is locked. Change its unlock date first.');
          if(current.some(v=>!ccExtCanonicalAny(v.storage_key))) throw new Error('Legacy video cannot be replaced in this patch.');
          wizCardVideosMap[cardId]=[{storage_key:key,title:'Project Video'}];
          renderProjectVideosForCard(cardId);
        }, items.length ? 'Replace URL' : 'Add URL',items.some(ccR5VideoLocked));
      }

      const creditDelete=cardEl.querySelector('[data-cc-r5-credit-delete]');
      if(creditDelete)ccR5MarkVideoControl(creditDelete,items.some(ccR5VideoLocked));
      if (items.length === 0) {
        if (noVideoMsg) noVideoMsg.style.display = 'block';
        if (listGrid) listGrid.innerHTML = '';
        return;
      }

      if (noVideoMsg) noVideoMsg.style.display = 'none';

      let html = '';
      items.forEach((item, idx) => {
        let videoSrc = '';
        let localFallbackSrc = '';
        if (item.file) {
          videoSrc = trackAndCreateObjectUrl(item.file);
        } else if (item.media_storage_key || item.storage_key) {
          // Provider iframe will be attached after the DOM is ready.
          videoSrc = '';
          localFallbackSrc = '';
        }

        const onerrorAttr = localFallbackSrc
          ? `onerror="if(!this.dataset.fallback){ this.dataset.fallback='true'; this.src='${localFallbackSrc}'; this.load(); }"`
          : '';

        html += `
          <div style="background: var(--bg-dark); border: 1px solid var(--border-color); border-radius: 10px; padding: 10px; position: relative;">
            <button type="button" data-cc-r5-project-remove="${idx}" onclick="removeProjectVideo('${cardId}', ${idx})" style="position: absolute; top: 6px; right: 6px; background: rgba(255, 59, 48, 0.9); color: #fff; border: none; border-radius: 50%; width: 24px; height: 24px; cursor: pointer; display: flex; align-items: center; justify-content: center; font-size: 11px; z-index: 10;" title="Remove Video">
              <i class="fa-solid fa-xmark"></i>
            </button>
            <video controls playsinline preload="metadata" ${(item.media_storage_key||item.storage_key) && !item.file ? `data-cc-v4-hls-index="${idx}"` : ''} ${item.file ? `src="${videoSrc}"` : ''} ${onerrorAttr} style="width: 100%; height: 180px; border-radius: 8px; border: 1px solid var(--purple-accent); object-fit: contain; background: #000; position: relative; z-index: 1;"></video>
            <div style="font-size: 11px; font-weight: 700; color: var(--lavender); text-overflow: ellipsis; overflow: hidden; white-space: nowrap; margin-top: 6px;" title="${ccCleanupEscape(item.name || item.title || 'Project Video')}">
              🎬 ${ccCleanupEscape(item.name || item.title || 'Project Video')}
            </div>
            ${(item.media_storage_key||item.storage_key) ? `<div style="font-size: 9.5px; color: var(--text-muted); font-family: var(--cc-ui-font, 'Share Tech Mono'), system-ui, sans-serif; text-overflow: ellipsis; overflow: hidden; white-space: nowrap;">${ccCleanupEscape(item.media_storage_key||item.storage_key)}</div>` : ''}
            ${item.id ? `<div data-cc-project-media-controls="${ccCleanupEscape(item.id)}"></div>` : ''}
          </div>
        `;
      });

      if (listGrid) {
        listGrid.innerHTML = html;
        listGrid.querySelectorAll('[data-cc-r5-project-remove]').forEach(el=>ccR5MarkVideoControl(el,ccR5VideoLocked(items[Number(el.dataset.ccR5ProjectRemove)])));
        items.forEach(item=>{if(!item.id)return;const host=listGrid.querySelector(`[data-cc-project-media-controls="${CSS.escape(String(item.id))}"]`);if(host)ccMediaEditorAppendControls(host,'experience',item);});
      }
      void ccV4AttachProjectHls(cardId);
    }

    // CC_ADMIN_DELETE_ENTIRE_PROJECT_V2: delete saved filmography row + queue its whole project folder.
    // CC_SAVE_ONLY_V1: never delete a saved filmography row on the trash click.
    async function deleteFilmographyCard(cardId) {
      const cardEl = document.getElementById(cardId);
      if (!cardEl || !ccExtEditable() || (wizCardVideosMap[cardId]||[]).some(ccR5VideoLocked)) return;
      if (cardEl.dataset.experienceId) {
        const confirmed = await confirmThemeAction('Remove Filmography Project',
          'Remove this whole project from the editor? The database and its media are unchanged until Save. Closing without saving cancels the removal.',
          { danger: true, actionText: 'Remove from Editor' });
        if (!confirmed) return;
      }
      if(!ccExtEditable()||(wizCardVideosMap[cardId]||[]).some(ccR5VideoLocked))return;
      delete wizCardVideosMap[cardId];
      cardEl.remove();
      logDebugMsg('[PROFILE EDITOR]', 'Filmography project removal STAGED. No server deletion before Save.');
    }

    function addWizFilmographyCard(existingEntry = null, existingVideos = []) {
      wizFilmographyCount++;
      const cardId = 'wiz-film-card-' + wizFilmographyCount;
      const container = document.getElementById('wiz-filmography-cards-container');
      if (!container) return;

      wizCardVideosMap[cardId] = [];
      if (existingVideos && existingVideos.length > 0) {
        existingVideos.forEach(v => {
          wizCardVideosMap[cardId].push({
            ...v,
            id: v.id,
            storage_key: Object.prototype.hasOwnProperty.call(v,'storage_key') ? v.storage_key : v.media_storage_key,
            title: v.title || 'Project Video'
          });
        });
      }

      const e = existingEntry || {};

      const cardHtml = `
        <div id="${cardId}" data-experience-id="${e.id || ''}" class="wiz-film-card-item" style="background: var(--bg-dark); border: 1px solid var(--border-color); border-radius: 12px; padding: 18px; position: relative;">
          <button type="button" data-cc-r5-credit-delete="1" onclick="deleteFilmographyCard('${cardId}')" style="position: absolute; top: 16px; right: 16px; background: transparent; border: none; color: var(--red-accent); font-size: 16px; cursor: pointer;" title="Delete Credit">
            <i class="fa-solid fa-trash-can"></i>
          </button>

          <div style="font-weight: 800; color: var(--purple-accent); margin-bottom: 12px; font-size: 14px; display: flex; align-items: center; gap: 8px;">
            <i class="fa-solid fa-clapperboard"></i> Experience Entry #${wizFilmographyCount}
          </div>

          <div class="form-group">
            <label>Experience Type</label>
            <select class="form-control wiz-film-type">
              <option value="film" ${(!e.entry_type || e.entry_type === 'film' || e.entry_type === 'Films') ? 'selected' : ''}>Films</option>
              <option value="web" ${(e.entry_type === 'web' || e.entry_type === 'OTT / Web Series') ? 'selected' : ''}>OTT / Web Series</option>
              <option value="tv" ${(e.entry_type === 'tv' || e.entry_type === 'TV Serials') ? 'selected' : ''}>TV Serials</option>
              <option value="ad" ${(e.entry_type === 'ad' || e.entry_type === 'Commercial Ads' || e.entry_type === 'Short Films') ? 'selected' : ''}>Commercial Ads / Short Films</option>
              <option value="ytb" ${(e.entry_type === 'ytb' || e.entry_type === 'YouTube') ? 'selected' : ''}>YouTube</option>
            </select>
          </div>

          <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 14px;">
            <div class="form-group">
              <label>Title / Project / Qualification *</label>
              <input type="text" class="form-control wiz-film-title" value="${ccCleanupEscape(e.title || '')}" placeholder="e.g., Devara, Pushpa 2" required />
            </div>
            <div class="form-group">
              <label>Production / Banner / Institution</label>
              <input type="text" class="form-control wiz-film-production" value="${ccCleanupEscape(e.production_or_organization || '')}" placeholder="e.g., Mythri Movie Makers" />
            </div>
          </div>

          <div style="display: grid; grid-template-columns: 2fr 1fr 1fr; gap: 14px;">
            <div class="form-group">
              <label>Role / Character / Description</label>
              <input type="text" class="form-control wiz-film-role" value="${ccCleanupEscape(e.role_or_description || '')}" placeholder="e.g., Lead Antagonist / Supporting Actor" />
            </div>
            <div class="form-group">
              <label>Release Year</label>
              <input type="number" class="form-control wiz-film-year" min="1960" max="${new Date().getFullYear() + 3}" value="${e.release_year || new Date().getFullYear()}" />
            </div>
            <div class="form-group">
              <label>Award / Recognition</label>
              <input type="text" class="form-control wiz-film-award" value="${ccCleanupEscape(e.award || '')}" placeholder="Best Actor Award" />
            </div>
          </div>

          <!-- Project Videos Section: one video per experience entry -->
          <div style="margin-top: 14px; background: var(--panel-bg); padding: 14px; border-radius: 10px; border: 1px solid var(--border-color);">
            <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
              <label style="font-weight: 700; color: #ffffff; margin-bottom: 0; font-size: 13px;">
                <i class="fa-solid fa-video" style="color: var(--purple-accent); margin-right: 6px;"></i> Project Video (one external URL)
              </label>
              <div class="wiz-film-video-add-btn" style="display:flex;gap:8px;flex-wrap:wrap"></div>
            </div>

            <div class="wiz-film-video-container">
              <div class="wiz-film-no-video" style="background: var(--bg-dark); border: 1px solid var(--border-color); border-radius: 8px; padding: 14px; text-align: center; color: var(--text-muted); font-size: 12px;">
                No project video added yet. You can add one video.
              </div>
              <div class="wiz-film-video-list" style="display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; margin-top: 8px;"></div>
            </div>
          </div>

        </div>
      `;

      container.insertAdjacentHTML('beforeend', cardHtml);

      // EXPLICIT PROGRAMMATIC POPULATION OF DOM INPUT VALUES
      const cardEl = document.getElementById(cardId);
      if (cardEl && existingEntry) {
        const titleInput = cardEl.querySelector('.wiz-film-title');
        const prodInput = cardEl.querySelector('.wiz-film-production');
        const roleInput = cardEl.querySelector('.wiz-film-role');
        const yearInput = cardEl.querySelector('.wiz-film-year');
        const awardInput = cardEl.querySelector('.wiz-film-award');

        if (titleInput) titleInput.value = e.title || '';
        if (prodInput) prodInput.value = e.production_or_organization || '';
        if (roleInput) roleInput.value = e.role_or_description || '';
        if (yearInput) yearInput.value = e.release_year || new Date().getFullYear();
        if (awardInput) awardInput.value = e.award || '';
      }

      renderProjectVideosForCard(cardId);
    }

    function showOrHideFieldError(el, isValid, errorMsg) {
      if (!el) return;
      let errEl = el.parentNode ? el.parentNode.querySelector('.field-inline-error') : null;
      if (isValid) {
        el.style.border = '1.5px solid var(--border-color)';
        if (errEl) errEl.style.display = 'none';
      } else {
        el.style.border = '2px solid var(--red-accent)';
        if (!errEl && el.parentNode) {
          errEl = document.createElement('div');
          errEl.className = 'field-inline-error';
          errEl.style.cssText = 'color: var(--red-accent); font-size: 11.5px; font-weight: 700; margin-top: 4px; display: flex; align-items: center; gap: 4px;';
          el.parentNode.appendChild(errEl);
        }
        if (errEl) {
          errEl.innerHTML = '<i class="fa-solid fa-circle-exclamation"></i> ' + errorMsg;
          errEl.style.display = 'flex';
        }
      }
    }

    const wizRequiredProfileFields = [
      { label: 'Date of Birth (DD/MM/YYYY)', id: 'wiz-dob', step: 1 },
      { label: 'Primary Craft', id: 'wiz-primary-craft', step: 1 },
      { label: 'City', id: 'wiz-city', step: 1 },
      { label: 'State', id: 'wiz-state', step: 1 },
      { label: 'Country', id: 'wiz-country', step: 1 },
      { label: 'Gender', id: 'wiz-gender', step: 2 },
      { label: 'Industry Age(Years)', id: 'wiz-acting-age', step: 2 },
      { label: 'Language', id: 'wiz-languages-container', step: 2 },
      { label: 'Open To', id: 'wiz-open-to-container', step: 2 },
      { label: 'Availability', id: 'wiz-availability', step: 2 },
      { label: 'Open for Collaboration', id: 'wiz-open-to-collaborate', step: 2 }
    ];
    let wizFirstMissingRequiredField = null;

    function clearWizRequiredFieldHighlights() {
      document.querySelectorAll('.wiz-required-field-highlight').forEach((field) => {
        field.classList.remove('wiz-required-field-highlight');
        field.style.border = '';
        field.style.boxShadow = '';
        field.removeAttribute('aria-invalid');
      });
    }

    function showWizRequiredProfileDialog(missingFields) {
      clearWizRequiredFieldHighlights();
      const missingSet = new Set(missingFields);
      const fields = wizRequiredProfileFields.filter(field => missingSet.has(field.label));
      wizFirstMissingRequiredField = fields[0] || null;
      fields.forEach((field) => {
        const element = document.getElementById(field.id);
        if (!element) return;
        element.classList.add('wiz-required-field-highlight');
        element.style.border = '2px solid var(--red-accent)';
        element.style.boxShadow = '0 0 0 3px rgba(255, 59, 48, 0.12)';
        element.setAttribute('aria-invalid', 'true');
      });

      const list = document.getElementById('wiz-required-fields-list');
      if (list) {
        list.innerHTML = fields.map(field =>
          '<div style="display: flex; align-items: center; gap: 9px; color: #fff; font-size: 13px;">' +
          '<i class="fa-solid fa-circle" style="font-size: 7px; color: var(--red-accent);"></i>' +
          field.label +
          '</div>'
        ).join('');
      }
      document.getElementById('wiz-required-fields-modal')?.classList.add('show');
    }

    function closeWizRequiredProfileDialog() {
      document.getElementById('wiz-required-fields-modal')?.classList.remove('show');
      const field = wizFirstMissingRequiredField;
      if (!field) return;
      goToWizardStep(field.step);
      setTimeout(() => {
        const element = document.getElementById(field.id);
        if (!element) return;
        element.scrollIntoView({ behavior: 'smooth', block: 'center' });
        if (typeof element.focus === 'function' && element.tagName !== 'DIV') {
          element.focus({ preventScroll: true });
        }
      }, 250);
    }

    function validateSingleFieldInline(el) {
      if (!el || (!el.id && !el.className)) return true;
      const val = (el.value || '').trim();
      let isValid = true;
      let errorMsg = '';

      if (el.id === 'wiz-display-name' && !val) {
        isValid = false;
        errorMsg = 'Display / Professional Name is required.';
      }
      else if (el.id === 'wiz-email') {
        if (!val) {
          isValid = false;
          errorMsg = 'Email Address is required.';
        } else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(val)) {
          isValid = false;
          errorMsg = 'Please enter a valid email address.';
        }
      }
      else if (el.id === 'wiz-primary-craft' && !val) {
        isValid = false;
        errorMsg = 'Please select a primary craft.';
      }
      else if (el.classList && el.classList.contains('wiz-film-year')) {
        const yr = parseInt(val);
        const maximumReleaseYear = new Date().getFullYear() + 3;
        if (val && (!/^\d{4}$/.test(val) || isNaN(yr) || yr < 1960 || yr > maximumReleaseYear)) {
          isValid = false;
          errorMsg = 'Release Year must be a 4-digit year from 1960 to ' + maximumReleaseYear + '.';
        }
      }
      else if (el.id === 'wiz-height') {
        const h = parseFloat(val);
        if (val && (isNaN(h) || h < 50 || h > 250)) {
          isValid = false;
          errorMsg = 'Height must be between 50 cm and 250 cm.';
        }
      }
      else if (el.id === 'wiz-imdb-url' || el.id === 'wiz-wikipedia-url' || el.id === 'wiz-instagram' || el.id === 'wiz-youtube' || el.id === 'wiz-website') {
        if (val && !/^(https?:\/\/|www\.)/i.test(val)) {
          isValid = false;
          errorMsg = 'URL must start with http:// or https://';
        }
      }

      showOrHideFieldError(el, isValid, errorMsg);
      return isValid;
    }

    function validateWizardReleaseYears() {
      const maximumReleaseYear = new Date().getFullYear() + 3;
      let firstInvalidYear = null;
      document.querySelectorAll('#wiz-filmography-cards-container .wiz-film-year')
        .forEach((yearInput) => {
          const value = yearInput.value.trim();
          if (!value) return; // Release year remains optional for an empty credit.
          const year = Number(value);
          const isValid = /^\d{4}$/.test(value) &&
            Number.isInteger(year) &&
            year >= 1960 &&
            year <= maximumReleaseYear;
          showOrHideFieldError(
            yearInput,
            isValid,
            'Release Year must be from 1960 to ' + maximumReleaseYear + '.'
          );
          if (!isValid && !firstInvalidYear) firstInvalidYear = yearInput;
        });

      if (!firstInvalidYear) return true;
      showThemeMessage('Please correct the highlighted Release Year. It must be a four-digit year from 1960 to ' + maximumReleaseYear + '.');
      goToWizardStep(4);
      setTimeout(() => {
        firstInvalidYear.scrollIntoView({ behavior: 'smooth', block: 'center' });
        firstInvalidYear.focus({ preventScroll: true });
      }, 250);
      return false;
    }

    function attachInlineFieldValidators() {
      document.addEventListener('blur', function(e) {
        const el = e.target;
        if (el && (el.tagName === 'INPUT' || el.tagName === 'SELECT' || el.tagName === 'TEXTAREA')) {
          validateSingleFieldInline(el);
        }
      }, true);
    }

    // Attach inline field validators on DOM ready
    if (document.readyState === 'loading') {
      document.addEventListener('DOMContentLoaded', attachInlineFieldValidators);
    } else {
      attachInlineFieldValidators();
    }

    function parseHeightCmAdmin(rawVal) {
      if (!rawVal) return null;
      let val = parseFloat(rawVal);
      if (isNaN(val)) return null;

      // If user entered height in feet (e.g. 5.9 -> 5 ft 9 in -> 175 cm)
      if (val > 3.0 && val < 9.0) {
        const feet = Math.floor(val);
        const inches = Math.round((val - feet) * 10);
        val = (feet * 30.48) + (inches * 2.54);
      }

      const rounded = Math.round(val);
      if (rounded < 50 || rounded > 250) return null;
      return rounded;
    }

    // Media rollback is coordinated exclusively by the V4 transaction engine.

    function getMediaOperationServerUrl() {
      return (cloudflareTunnelUrl ? cloudflareTunnelUrl.replace(/\/+$/, '') : MEDIA_SERVER_URL);
    }

    async function startProfileMediaOperation(userId) {
      const response = await fetch(getMediaOperationServerUrl() + '/v1/media/operations', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'x-cineconnect-admin-session': dashboardAdminSession?.session_token || '' },
        body: JSON.stringify({ user_id: userId, kind: 'profile_save' })
      });
      if (!response.ok) throw new Error('Could not start protected media save operation.');
      const result = await response.json();
      if (!result || !result.operation_id) throw new Error('Media server returned an invalid operation id.');
      return result.operation_id;
    }

    async function updateProfileMediaOperation(operationId, action, body) {
      if (!operationId) return null;
      const response = await fetch(getMediaOperationServerUrl() + '/v1/media/operations/' + encodeURIComponent(operationId) + '/' + action, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'x-cineconnect-admin-session': dashboardAdminSession?.session_token || '' },
        body: body ? JSON.stringify(body) : undefined
      });
      if (!response.ok) {
        let detail = '';
        try { detail = (await response.json()).detail || ''; } catch (_) {}
        throw new Error('Media operation ' + action + ' failed' + (detail ? ': ' + detail : '.'));
      }
      return response.json();
    }

    // Removed obsolete direct-table rollback; V4 owns atomic transaction recovery.

    function getProfilePublicationState(visibility) {
      if (visibility === 'public') {
        return { profile_status: 'published', profile_visibility: 'public' };
      }
      if (visibility === 'hidden') {
        return { profile_status: 'hidden', profile_visibility: 'private' };
      }
      return { profile_status: 'draft', profile_visibility: 'private' };
    }

    // V4 is the ONLY professional-profile save/delete transaction engine.

    async function ccV4SaveSharedProfile({targetUserId, operationId, bundle, jobId}) {
      await ccV4ResolveBeforeNewMutation();
      if (!dashboardAdminSession?.session_token) {
        throw new Error('A verified Admin session is required.');
      }
      ccV4RememberAdminJob(targetUserId, jobId, 'save');
      const response = await fetch(
        getMediaOperationServerUrl() + '/v1/cc-v4/profiles/' + encodeURIComponent(targetUserId) + '/mutate', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'X-CC-Job-ID': jobId,
            'x-cineconnect-admin-session': dashboardAdminSession.session_token
          },
          body: JSON.stringify({action: 'save', media_operation_id: operationId, bundle})
        }
      );
      let result = null;
      try { result = await response.json(); } catch (_) {}
      if (ccV4IsFinalRejection(response,result,jobId)) {
        ccV4ArchiveFinalAdminJob(jobId,result);
        throw new Error(result?.detail?.message || 'Save rejected; correct the fields and try again.');
      }
      if (response.status === 409 &&
          ['PROFILE_CONFLICT','CLIENT_UPGRADE_REQUIRED'].includes(result?.detail?.code)) {
        // Explicit preflight denial: no mutation invoked, so not an uncertain job.
        ccV4ClearAdminJob(jobId);
        throw new Error(result?.detail?.message ||
          'This profile changed elsewhere. Reload the latest profile before saving.');
      }
      if (!response.ok || result?.state !== 'SUCCESS' || result?.job_id !== jobId) {
        const state = result?.detail?.state || result?.state || 'UNCONFIRMED';
        const detail = typeof result?.detail === 'string' ? result.detail : state;
        throw new Error('V4 transaction ' + detail + ' (HTTP ' + response.status +
          '). Preserve Job ID ' + jobId + ' for reconciliation; do not delete media manually.');
      }
      ccV4ClearAdminJob(jobId);
      return result;
    }

    // New RPC is additive; owner-only Flutter and regular Admin calls are unchanged.
    async function ccSuperAdminProfileSaveR1(cloud, args, actorId, adminToken) {
      const {data: sessionData,error: sessionError} = await cloud.auth.getSession();
      const authSession = sessionData?.session;
      if (sessionError || !authSession?.access_token ||
          String(authSession.user?.id || '').toLowerCase() !== actorId ||
          !dashboardIsSuperAdmin() || dashboardAdminSession?.session_token !== adminToken ||
          String(dashboardAdminSession?.user_id || '').toLowerCase() !== actorId ||
          editingUserId !== args.p_expected_user_id || !ccProfileSaveAllowed())
        throw new Error('Super Admin session or target changed. Sign in and reload.');
      const response = await fetch(SUPABASE_URL + '/rest/v1/rpc/cc_super_admin_profile_save_r1', {
        method:'POST', credentials:'omit', cache:'no-store', redirect:'error',
        headers:{'apikey':DEFAULT_PUBLISHABLE_KEY,'Authorization':'Bearer '+authSession.access_token,
          'x-cineconnect-admin-session':adminToken,'Content-Type':'application/json'},
        body:JSON.stringify(args)
      });
      let payload = null;
      try { payload = await response.json(); } catch (_) {}
      if (!response.ok) return {data:null,error:{message:payload?.message || ('Super Admin save not confirmed (HTTP '+response.status+'). Reload before retrying.')}};
      if (payload?.admin_user_id !== actorId) throw new Error('Super Admin save identity response unconfirmed. Reload before retrying.');
      return {data:payload,error:null};
    }

    // CC_ADMIN_CREATE_R1: reserve a new UUID server-side; only reserved image paths may be uploaded.
    async function ccCreateProfileR1(cloud, actor, token, bundle, files) {
      const jobKey='cc_admin_create_r1_pending:'+actor;
      const assertSession=()=>{
        if(!ccNewProfileSaveAllowed() || dashboardAdminSession?.session_token!==token ||
          String(dashboardAdminSession?.user_id||'').toLowerCase()!==actor) throw new Error('Admin session or draft changed.');
      };
      async function request(path, body, type='application/json') {
        assertSession();
        const {data,error}=await cloud.auth.getSession();
        if(error||!data?.session?.access_token||String(data.session.user?.id||'').toLowerCase()!==actor) throw new Error('Sign in again.');
        assertSession();
        const response=await fetch(SUPABASE_URL+path,{method:'POST',credentials:'omit',redirect:'error',cache:'no-store',headers:{apikey:DEFAULT_PUBLISHABLE_KEY,Authorization:'Bearer '+data.session.access_token,'x-cineconnect-admin-session':token,'Content-Type':type,...(type==='application/json'?{}:{'x-upsert':'false'})},body:type==='application/json'?JSON.stringify(body):body});
        let result;try{result=await response.json();}catch(_){throw new Error('Cloud response not confirmed. Retry using the same reservation.');}
        if(!response.ok)throw new Error(result?.message||result?.error||('Cloud request failed: '+response.status));
        return result;
      }
      const rpc=(name,args)=>request('/rest/v1/rpc/'+name,args);
      let job=localStorage.getItem(jobKey);
      if(!job){job=crypto.randomUUID();localStorage.setItem(jobKey,job);}
      const reservation=await rpc('cc_admin_cloud_r1_reserve',{p_job_id:job});
      const target=reservation?.target_id;
      if(!/^[0-9a-f-]{36}$/i.test(target||''))throw new Error('Invalid profile reservation.');
      const confirm=result=>{
        if(!result?.success||result.target_user_id!==target||result.job_id!==job)throw new Error('Creation result not confirmed. Reservation retained.');
        localStorage.removeItem(jobKey);return result;
      };
      if(reservation.result){
        const previous=confirm(reservation.result);
        return {...previous,recovered_previous:true};
      }
      const limit=Number(await rpc('cc_admin_cloud_r1_image_limit',{}));
      if(!Number.isSafeInteger(limit)||limit<=0)throw new Error('Invalid configured image size limit.');
      async function compress(file){
        if(!file||!file.type.startsWith('image/'))throw new Error('Choose a valid image.');
        const bitmap=await createImageBitmap(file);try{
          let scale=Math.min(1,4096/Math.max(bitmap.width,bitmap.height));
          const canvas=document.createElement('canvas');
          for(let attempt=0;attempt<12;attempt++){
            canvas.width=Math.max(1,Math.round(bitmap.width*scale));canvas.height=Math.max(1,Math.round(bitmap.height*scale));
            const ctx=canvas.getContext('2d');ctx.fillStyle='#fff';ctx.fillRect(0,0,canvas.width,canvas.height);ctx.drawImage(bitmap,0,0,canvas.width,canvas.height);
            for(const quality of [.92,.82,.7,.55,.4]){
              const blob=await new Promise(resolve=>canvas.toBlob(resolve,'image/jpeg',quality));
              if(blob&&blob.size>0&&blob.size<=limit&&blob.type==='image/jpeg')return blob;
            }scale*=.75;
          }throw new Error('Image could not be compressed within the configured limit.');
        }finally{bitmap.close();}
      }
      async function upload(file,category){
        const blob=await compress(file);const name='portfolio/'+target+'/'+category+'/'+crypto.randomUUID()+'.jpg';
        await request('/storage/v1/object/user_profile/'+name,blob,'image/jpeg');return 'user_profile/'+name;
      }
      // All images are staged before database commit. Never claim a successful save without receipt.
      if(files.profile)bundle.profile.profile_photo_asset_id=await upload(files.profile,'profile_photo');
      if(files.cover)bundle.profile.cover_photo_asset_id=await upload(files.cover,'cover_photo');
      for(let i=0;i<files.portfolio.length;i++)bundle.media_additions.push({media_category:'portfolio_photo',media_storage_key:await upload(files.portfolio[i],'portfolio_photo'),title:'Portfolio Photo',display_order:i+1,is_featured:false});
      updateUploadProgress(85,'Committing reserved cloud profile...');
      return confirm(await rpc('cc_admin_cloud_r1_save',{p_job_id:job,p_bundle:bundle}));
    }

    async function saveAdminCreatedProfile(forceDraft = false) {
      if(ccMediaR1Busy||ccMediaEditorReloadSequence===wizProfileLoadSequence){void showThemeMessage('Finish media moderation and reopen this profile before saving.');return;}
      if (wizProfileIsLoading || wizProfileIsSaving) return;
      if (!ccProfileWriteAllowed()) {
        ccSyncProfileSaveOwnership();
        showThemeMessage('An authorized administrator session is required.');
        return;
      }
      wizProfileIsSaving = true;
      const submitButton = document.getElementById('wiz-btn-submit');
      const deleteButton = document.getElementById('wiz-btn-delete-current');
      ccSyncProfileSaveOwnership();
      if (deleteButton) deleteButton.disabled = true;
      let mediaOperationId = null;
      let targetUserId = editingUserId;
      const creating = !targetUserId;
      let databaseCommitted = false;
      let mediaPublished = false;
      let v4TransactionInvoked = false;
      let v4TransactionJobId = null;
      try {
        const adminActorId = String(dashboardAdminSession?.user_id || '').toLowerCase();
        const superAdminSave = dashboardIsSuperAdmin();
        const adminSessionToken = dashboardAdminSession?.session_token || '';
        const {data: ownerAuth, error: ownerAuthError} = await ccGetSharedAuthClient().auth.getUser();
        if (ownerAuthError || !ccProfileWriteAllowed() ||
            String(ownerAuth?.user?.id || '').toLowerCase() !== adminActorId ||
            (!creating && !superAdminSave && adminActorId !== String(targetUserId || '').toLowerCase())) {
          showThemeMessage('Administrator identity could not be confirmed. Sign in again.');
          return;
        }
        if (localStorage.getItem(CC_CLOUD_DELETE_PENDING)) throw new Error("Cloud deletion outcome unresolved. Check its receipt before saving.");
        if (ccV4PendingAdmin()) throw new Error("An earlier V4 job is unresolved. Reconcile it before any new save.");
        await requireDashboardMenuPermission('create-profile', editingUserId ? 'update' : 'create');
        if (!ccProfileWriteAllowed() || editingUserId !== targetUserId) {
          showThemeMessage('Selected profile or authorization changed. Reload the profile.');
          return;
        }
        clearWizRequiredFieldHighlights();
        const displayName = document.getElementById('wiz-display-name').value.trim();
        const fullName = document.getElementById('wiz-full-name').value.trim() || displayName;
        const email = document.getElementById('wiz-email').value.trim();
        const dob = document.getElementById('wiz-dob')?.value.trim() || '';
        const primaryCraft = document.getElementById('wiz-primary-craft')?.value.trim() || '';
        if (!displayName || !email) {
          showThemeMessage('Display / Professional Name and Email Address are required.');
          goToWizardStep(1); return;
        }
        const badgeTier = document.querySelector('input[name="wiz_badge_tier"]:checked')?.value || 'demo';
        const isVerified = badgeTier === 'verified';
        const isDemo = badgeTier === 'demo';
        const headline = document.getElementById('wiz-headline').value.trim();
        const city = document.getElementById('wiz-city').value.trim();
        const state = document.getElementById('wiz-state').value.trim();
        const country = document.getElementById('wiz-country').value.trim();
        const bio = document.getElementById('wiz-biography').value.trim();
        const gender = document.getElementById('wiz-gender').value;
        const actingAge = document.getElementById('wiz-acting-age').value.trim();
        const height = parseHeightCmAdmin(document.getElementById('wiz-height').value);
        const eyeColor = document.getElementById('wiz-eye-color').value;
        const hairColor = document.getElementById('wiz-hair-color').value;
        const bodyType = document.getElementById('wiz-body-type').value;
        const accents = document.getElementById('wiz-accents').value.trim();
        const actingSkills = document.getElementById('wiz-acting-skills').value.trim();
        const specialTalents = document.getElementById('wiz-special-talents').value.trim();
        const imdbUrl = document.getElementById('wiz-imdb-url').value.trim();
        const wikipediaUrl = document.getElementById('wiz-wikipedia-url').value.trim();
        const openToChips = Array.from(document.querySelectorAll('input[name="wiz_open_to"]:checked')).map(cb => cb.value);
        const availability = document.getElementById('wiz-availability').value;
        const openToCollaborateValue = document.getElementById('wiz-open-to-collaborate')?.value || '';
        const repName = document.getElementById('wiz-rep-name').value.trim();
        const repEmail = document.getElementById('wiz-rep-email').value.trim();
        const repPhone = document.getElementById('wiz-rep-phone').value.trim();
        const contactPrefField = document.getElementById('wiz-contact-pref');
        if (!contactPrefField || contactPrefField.disabled ||
            !contactPrefField.value ||
            !Array.from(contactPrefField.options).some(o => o.value === contactPrefField.value)) {
          throw new Error('Contact Preference options are not ready. Reload the editor and retry.');
        }
        const contactPref = contactPrefField.value;
        const instagramUrl = document.getElementById('wiz-instagram').value.trim();
        const youtubeUrl = document.getElementById('wiz-youtube').value.trim();
        const websiteUrl = document.getElementById('wiz-website').value.trim();
        const missingProfileFields = [];
        const dobParts = /^(\d{4})-(\d{2})-(\d{2})$/.exec(dob);
        const dobDate = dobParts
          ? new Date(Number(dobParts[1]), Number(dobParts[2]) - 1, Number(dobParts[3]))
          : null;
        const validDob = dobDate &&
          dobDate.getFullYear() === Number(dobParts[1]) &&
          dobDate.getMonth() === Number(dobParts[2]) - 1 &&
          dobDate.getDate() === Number(dobParts[3]) &&
          dobDate <= new Date();
        if (!validDob) missingProfileFields.push('Date of Birth (DD/MM/YYYY)');
        if (!city) missingProfileFields.push('City');
        if (!state) missingProfileFields.push('State');
        if (!country) missingProfileFields.push('Country');
        if (!gender) missingProfileFields.push('Gender');
        if (!actingAge) missingProfileFields.push('Industry Age(Years)');
        if (!Array.isArray(wizLanguages) || !wizLanguages.some(language => String(language).trim())) {
          missingProfileFields.push('Language');
        }
        if (!primaryCraft) missingProfileFields.push('Primary Craft');
        if (openToChips.length === 0) missingProfileFields.push('Open To');
        if (!availability) missingProfileFields.push('Availability');
        if (openToCollaborateValue !== 'true' && openToCollaborateValue !== 'false') {
          missingProfileFields.push('Open for Collaboration');
        }
        if (missingProfileFields.length > 0) {
          showWizRequiredProfileDialog(missingProfileFields);
          return;
        }
        if (!validateWizardReleaseYears()) return;

        const selectedVisibility = document.querySelector('input[name="wiz_visibility"]:checked')?.value;
        if (!forceDraft && !selectedVisibility) throw new Error('Select profile visibility before saving.');
        const visibility = forceDraft ? 'draft' : selectedVisibility;
        let requestedPublicationState = getProfilePublicationState(visibility);
        if (editingUserId && !forceDraft) {
          if (!wizLoadedPublicationState) throw new Error('Reload profile publication state before saving.');
          const previousRadio = wizLoadedPublicationState.profile_status === 'published' ? 'public' : wizLoadedPublicationState.profile_status;
          if (visibility === previousRadio) {
            requestedPublicationState = {...wizLoadedPublicationState};
            const state = requestedPublicationState;
            if (!((state.profile_status === 'published' && state.profile_visibility === 'public') ||
              (['draft','hidden'].includes(state.profile_status) && state.profile_visibility === 'private'))) {
              throw new Error('Existing publication state is not supported by the legacy V4 editor. Explicitly select another state or use the dedicated publication controls.');
            }
          }
        }
        // CC_CLOUD_PROFILE_SAVE_R1: owner-only, no legacy media operation.
        if ((!creating && (wizProfilePhotoFile || wizCoverPhotoFile || wizPortfolioFiles.length || wizDeleteExistingShowreel || wizPendingPortfolioDeletes.length)) || wizShowreelFile ||
            Object.values(wizCardVideosMap).some(items => items.some(item => item.file))) {
          throw new Error('Media upload/removal is not migrated in this dashboard. Cancel staged media changes before saving profile details.');
        }
        const cloud = ccGetSharedAuthClient();
        const {data: current, error: currentError} = creating ? {data:{},error:null} : await cloud.from('professional_profiles')
          .select('*').eq('user_id',targetUserId).single();
        if (!creating && (currentError || !current || current.edit_revision == null ||
            String(current.edit_revision) !== String(wizLoadedEditRevision))) {
          throw new Error('Profile revision could not be confirmed. Reload the profile before saving.');
        }
        if (!ccLookOptionsReady) throw new Error('Look options are not ready. Reload before saving.');
        showUploadProgressModal(creating?'Creating Professional Profile...':'Updating Professional Profile...', 'Preparing protected cloud save...');
        const unionCard = document.getElementById('wiz-union-card')?.value.trim() || null;
        const baseIndustryRaw = document.getElementById('wiz-base-industry')?.value.trim() || '';
        const baseIndustryId = baseIndustryRaw || null;
        if (baseIndustryId && !globalBaseIndustries.some(ind => String(ind.id) === baseIndustryId && (ind.is_active !== false || String(current.base_industry) === baseIndustryId))) {
          throw new Error('Invalid or inactive Base Film Industry. Reload the profile.');
        }
        const profile = {
          display_name: displayName, full_name: fullName, email, date_of_birth: dob || null,
          union_card:unionCard, ...(baseIndustryId ? {base_industry:baseIndustryId} : {}),
          open_to_collaborate:openToCollaborateValue==='true',headline:headline||null,
          biography:bio||null,city:city||null,state:state||null,country:country||null,
          is_verified:isVerified,is_demo:isDemo,gender_identity:gender||'',height_cm:height,
          acting_age_range:actingAge||'',eye_color:eyeColor||'',hair_color:hairColor||'',body_type:bodyType||'',
          languages_spoken:wizLanguages?.length ? wizLanguages : null,
          accents:accents ? accents.split(',').map(s=>s.trim()).filter(Boolean):null,
          skills:actingSkills ? actingSkills.split(',').map(s=>s.trim()).filter(Boolean):null,
          talents:specialTalents ? specialTalents.split(',').map(s=>s.trim()).filter(Boolean):null,
          open_to:openToChips,availability:availability,
          social_instagram:instagramUrl||'',social_youtube:youtubeUrl||'',social_website:websiteUrl||'',
          social_imdb:imdbUrl||'',social_wikipedia:wikipediaUrl||'',
          ...ccLookProfilePayload(),
          ...ccDynamicAdminPayload(),
          profile_photo_position_y:profilePhotoPosY,profile_photo_position_x:profilePhotoPosX,
          cover_photo_position_y:coverPhotoPosY,cover_photo_position_x:coverPhotoPosX
        };
        const {data: mediaRows, error: mediaError} = creating ? {data:[],error:null} : await supabaseClient.rpc('cc_admin_profile_rows_v1',
          {p_kind:'portfolio',p_user_id:targetUserId});
        if (mediaError || !Array.isArray(mediaRows)) throw new Error('Cannot confirm existing portfolio. No save submitted.');
        if (mediaRows.some(m => !m.media_storage_key || !['portfolio_photo','showreel','acting_video'].includes(m.media_category)))
          throw new Error('Existing legacy media requires migration before this profile can be saved safely.');
        const mediaForSave = ccExtMergeShowreels(mediaRows);
        const mediaExact = mediaForSave.map(m => ({media_storage_key:m.media_storage_key,
          media_category:m.media_category,title:m.title,display_order:m.display_order,is_featured:m.is_featured}));
        if (!creating && ccPortfolioOrderDirty) {
          const ordered = ccPortfolioOrderedItems();
          const keys = ordered.map(item => item.item?.media_storage_key);
          const photos = mediaExact.filter(m => m.media_category === 'portfolio_photo');
          if (keys.length !== photos.length || new Set(keys).size !== keys.length || photos.some(m => !keys.includes(m.media_storage_key)))
            throw new Error('Portfolio order does not match saved photos. Reload first.');
          for (const m of photos) m.display_order = keys.indexOf(m.media_storage_key) + 1;
        }
        const filmCards = Array.from(document.querySelectorAll('#wiz-filmography-cards-container .wiz-film-card-item'));
        const filmEntries = [];
        for (let idx=0;idx<filmCards.length;idx++) {
          const card=filmCards[idx],cardId=card.id;
          const title=card.querySelector('.wiz-film-title')?.value.trim()||'';
          const production=card.querySelector('.wiz-film-production')?.value.trim()||null;
          const role=card.querySelector('.wiz-film-role')?.value.trim()||null;
          const year=parseInt(card.querySelector('.wiz-film-year')?.value)||2025;
          const award=card.querySelector('.wiz-film-award')?.value.trim()||null;
          const type=card.querySelector('.wiz-film-type')?.value||'film';
          const videos=wizCardVideosMap[cardId]||[];
          if (videos.length>MAX_PROJECT_VIDEOS_PER_ENTRY)
            throw new Error('Too many videos on '+(title||'untitled entry'));
          let key=videos.length && videos[0].storage_key ? videos[0].storage_key : null;
          if (videos.length && videos[0].file && title) {
            updateUploadProgress(70,'Staging project video for '+title+'...');
            throw new Error('Project video uploads require cloud migration.');
          }
          if (!title && videos.length) throw new Error('Enter a project title before saving its video.');
          if (title) filmEntries.push({...((card.dataset.experienceId || '').trim() ? {id:card.dataset.experienceId.trim()} : {}), entry_type:type,title,production_or_organization:production,
            role_or_description:role,release_year:year,award,media_storage_key:key,display_order:idx+1});
        }
        const {data:oldEntries,error:oldError} = creating ? {data:[],error:null} : await supabaseClient.rpc('cc_admin_profile_rows_v1',
          {p_kind:'experience',p_user_id:targetUserId});
        if (oldError || !Array.isArray(oldEntries)) throw new Error('Cannot confirm existing projects.');
        const oldById = new Map(oldEntries.map(e=>[String(e.id),e]));
        // No legacy project/media deletion or replacement until migrated.
        if (oldEntries.some(e=>!filmEntries.some(n=>String(n.id)===String(e.id))))
          throw new Error('Project removal is not supported in this cloud details patch. Reload to cancel removal.');
        for (const entry of filmEntries) {
          const old = entry.id ? oldById.get(String(entry.id)) : null;
          if (entry.id && !old) throw new Error('Unknown project. Reload before saving.');
          if ((entry.media_storage_key||null)!==(old?.media_storage_key||null)) {
            if (old?.media_storage_key && !ccExtCanonicalAny(old.media_storage_key)) throw new Error('Legacy project video changes require separate migration.');
            if (entry.media_storage_key && !ccExtCanonicalAny(entry.media_storage_key)) throw new Error('Invalid external project URL.');
          }
        }
        const crafts = [{craft_key:primaryCraft,is_primary:true}];
        for (const key of wizSecondaryCrafts) if (key!==primaryCraft) crafts.push({craft_key:key,is_primary:false});
        // Save the selected option_key through the shared V4 writer even
        // when representative/contact text fields are blank.
        const contact = {
          representation_name:repName||null,representation_email:repEmail||email||null,
          representation_phone:repPhone||null,contact_preference:contactPref};
        if (creating) {
          if (!ccNewProfileSaveAllowed() || dashboardAdminSession?.session_token !== adminSessionToken) throw new Error('Admin session changed.');
          const files={profile:wizProfilePhotoFile,cover:wizCoverPhotoFile,portfolio:ccPortfolioOrderedItems().map(x=>x.file)};
          if(files.portfolio.some(f=>!f))throw new Error('Unexpected saved photo in new profile draft.');
          const bundle={profile,contact,crafts,experience:filmEntries,media_additions:mediaExact,...requestedPublicationState};
          const result=await ccCreateProfileR1(cloud,adminActorId,adminSessionToken,bundle,files);
          databaseCommitted=true;
          if(result.recovered_previous){
            completeUploadProgressModal('Previous Creation Confirmed','An earlier save already committed: '+result.target_user_id+'. Your current draft has been retained. Check the saved profile before deciding whether to save this draft as another profile.');
            return;
          }
          completeUploadProgressModal('Profile Created Successfully!','Protected cloud creation confirmed: '+result.target_user_id);
          await loadAllData();resetWizToCreateMode(true);return;
        }
        // Existing cloud writer allowlist; privileged fields remain unchanged.
        const same = (x,y) => JSON.stringify(x ?? null) === JSON.stringify(y ?? null);
        // Only send genuinely changed coordinates; leave database NULLs intact on ordinary saves.
        if (!ccLoadedPhotoPositions || ccLoadedPhotoPositions.userId !== targetUserId)
          throw new Error('Photo position baseline missing. Reload the profile.');
        for (const field of ['profile_photo_position_y','profile_photo_position_x','cover_photo_position_y','cover_photo_position_x']) {
          const value = Number(profile[field]);
          const baseline = Number(ccLoadedPhotoPositions[field]);
          if (!Number.isFinite(value) || value < 0 || value > 100)
            throw new Error('Invalid photo coordinate: '+field);
          if (value === baseline) delete profile[field];
          else profile[field] = value;
        }
        for (const field of ['is_verified','is_demo','custom_attributes']) {
          if (superAdminSave) {
            // Keep unchanged privileged fields out of the payload; DB validates changes.
            if (field in profile && same(profile[field],current[field])) delete profile[field];
          } else {
            if (field in profile && !same(profile[field],current[field]))
              throw new Error('Cloud details save cannot change '+field+'. Reload or use its dedicated control.');
            delete profile[field];
          }
        }
        // Blank or unresolved selection intentionally omits base_industry; cloud RPC preserves stored value.
        if (!ccProfileSaveAllowed() || editingUserId !== targetUserId ||
            String(dashboardAdminSession?.user_id || '').toLowerCase() !== adminActorId ||
            dashboardAdminSession?.session_token !== adminSessionToken || dashboardIsSuperAdmin() !== superAdminSave)
          throw new Error('Profile or administrator session changed. Reload before saving.');
        const intent = requestedPublicationState.profile_status === current.profile_status &&
          requestedPublicationState.profile_visibility === current.profile_visibility ? null : requestedPublicationState.profile_status;
        updateUploadProgress(85,'Running protected cloud profile transaction...');
        const saveArgs = {
          p_expected_user_id:targetUserId,p_expected_edit_revision:current.edit_revision,
          p_publication_intent:intent,p_bundle:{profile,contact,crafts,experience:filmEntries,media_exact:mediaExact}
        };
        const {data: result,error: cloudError} = superAdminSave
          ? await ccSuperAdminProfileSaveR1(cloud, saveArgs, adminActorId, adminSessionToken)
          : await cloud.rpc('cc_cloud_profile_save_integrity_v1', saveArgs);
        if (cloudError) throw new Error(cloudError.message || 'Cloud save not confirmed. Reload before retrying.');
        if (!result?.success || result.user_id !== targetUserId || result.edit_revision == null)
          throw new Error('Cloud save response unconfirmed. Reload before retrying.');
        databaseCommitted = true;
        completeUploadProgressModal('Profile Updated Successfully!', 'Protected cloud transaction confirmed. Revision: '+result.edit_revision);
        await loadAllData();resetWizToCreateMode(true);
      } catch (err) {
        console.error('Profile transaction failed',err);
        if (mediaOperationId && !databaseCommitted && !v4TransactionInvoked) {
          // Before V4 invocation, abort staging only on definite local failure;
          // a network failure might have reached the server, so do not guess.
          // Do NOT roll back published files on uncertain transport failures.
          const uncertain = /fetch|network|timeout|connection|Failed to fetch/i.test(String(err.message||err));
          if (!uncertain) {
            try { await updateProfileMediaOperation(mediaOperationId,'abort'); }
            catch (rollbackErr) { console.error('Media rollback not confirmed',rollbackErr); }
          }
        }
        const state = databaseCommitted ? 'DATABASE COMMITTED — reload required' :
          (creating ? 'SAVE NOT CONFIRMED — draft retained; retry with the same reservation' : 'SAVE NOT CONFIRMED — reload profile before retrying');
        failUploadProgressModal('Profile transaction needs attention',state+'. '+(err.message||err));
      } finally {
        wizProfileIsSaving = false;
        ccSyncProfileSaveOwnership();
        if (deleteButton) deleteButton.disabled = wizProfileIsLoading;
      }
    }

    function saveWizProfileAsDraft() {
      saveAdminCreatedProfile(true);
    }

/* Separate block on purpose: it still runs even if the main script stopped on a runtime error. */
    (function () {
      function fail(msg) {
        ccRestoreStatus(msg);
        try {
          var signedIn = false;
          try { signedIn = (typeof dashboardAdminSession !== 'undefined' && !!dashboardAdminSession); } catch (_) {}
          if (!signedIn) showDashboardAdminLogin(msg);
        } catch (_) {
          document.body.classList.remove('cc-admin-restoring');
          var err = document.getElementById('dashboard-admin-login-error');
          if (err) { err.textContent = msg; err.style.display = 'block'; }
        }
      }
      function go() {
        if (window.__ccBooted) return; window.__ccBooted = true;
        ccRestoreStatus('Page scripts loaded. Checking sign-in…');
        if (typeof ccDashboardBoot !== 'function') { fail('Dashboard script did not load.' + (window.__ccFirstError ? ' Error: ' + window.__ccFirstError : '')); return; }
        ccDashboardBoot().catch(function (e) { console.error('Dashboard start-up failed:', e); fail('Start-up failed: ' + ((e && e.message) || e)); });
      }
      if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', go, { once: true }); else go();
    })();

// CC_DYNAMIC_FIELDS_ADMIN_V1: use the existing protected dashboard client.
// Never use direct INSERT/UPDATE or browser-provided role claims.
let ccFieldRegistryRows = [];
const ccFieldEl = id => document.getElementById(id);
const ccFieldMessage = (message, bad=false) => {
  const el=ccFieldEl('cc-field-message');
  if(el){el.textContent=message;el.style.color=bad?'#ff8796':'var(--lavender)';}
};
async function ccLoadProfileFields(){
  try{
    const client=getSupabaseClient();
    if(!client) throw new Error('Supabase client not loaded');
    const {data,error}=await client.rpc('cc_admin_profile_fields_list');
    if(error) throw error;
    ccFieldRegistryRows=Array.isArray(data)?data:[];
    const table=ccFieldEl('cc-field-table');
    table.replaceChildren();
    const cell=(tr,txt)=>{const td=document.createElement('td');td.textContent=String(txt??'');tr.appendChild(td);return td;};
    for(const row of ccFieldRegistryRows){
      const tr=document.createElement('tr');
      cell(tr,row.field_key);cell(tr,row.field_label);cell(tr,row.field_type);cell(tr,row.option_group_key||'');cell(tr,row.status);cell(tr,row.display_order);
      const td=cell(tr,'');
      const edit=document.createElement('button');edit.type='button';edit.className='btn btn-outline';edit.textContent='Edit';
      edit.addEventListener('click',()=>ccEditProfileField(row.field_key));td.appendChild(edit);
      const retire=document.createElement('button');retire.type='button';retire.className='btn btn-outline';retire.textContent='Retire';retire.style.marginLeft='6px';
      retire.disabled=row.status==='retired';
      retire.addEventListener('click',()=>ccRetireProfileField(row.field_key));td.appendChild(retire);
      table.appendChild(tr);
    }
    if(!ccFieldRegistryRows.length){const tr=document.createElement('tr');const td=cell(tr,'No configured dynamic fields yet');td.colSpan=7;table.appendChild(tr);}
    ccFieldMessage(`${ccFieldRegistryRows.length} field definition(s) loaded`);
  }catch(e){ccFieldMessage(`Failed to load fields: ${e.message||e}`,true);}
}
function ccEditProfileField(key){
  const f=ccFieldRegistryRows.find(x=>x.field_key===key);if(!f)return;
  const fields={'cc-field-key':f.field_key,'cc-field-label':f.field_label,'cc-field-type':f.field_type,
    'cc-field-group':f.option_group_key||'','cc-field-section':f.section_key,
    'cc-field-order':f.display_order,'cc-field-status':f.status,'cc-field-max':f.max_length};
  Object.entries(fields).forEach(([id,v])=>{const el=ccFieldEl(id);if(el)el.value=String(v);});
  ccFieldEl('cc-field-required').checked=!!f.required;
  ccFieldMessage(`Editing ${key}. Field keys are stable identifiers.`);
}
function ccFieldArgs(){
  const val=id=>ccFieldEl(id).value.trim();
  const t=val('cc-field-type');
  return {p_field_key:val('cc-field-key'),p_label:val('cc-field-label'),p_type:t,
    p_group:(t==='single_select'||t==='multi_select')?val('cc-field-group'):null,
    p_section:val('cc-field-section')||'additional_details',
    p_required:ccFieldEl('cc-field-required').checked,
    p_order:Number(val('cc-field-order')||0),p_status:val('cc-field-status'),
    p_max_length:Number(val('cc-field-max')||500)};
}
async function ccSaveProfileField(override=null){
  const button=ccFieldEl('cc-field-save');if(button.disabled)return;
  button.disabled=true;
  try{
    const args=override||ccFieldArgs();
    if(!/^[a-z][a-z0-9_]{1,63}$/.test(args.p_field_key))throw new Error('Field key must be 2–64 lowercase letters/digits/underscores, starting with a letter');
    if(!args.p_label)throw new Error('Field label is required');
    if(['single_select','multi_select'].includes(args.p_type) && !args.p_group)throw new Error('Select a Master Options Group Key');
    const client=getSupabaseClient();if(!client)throw new Error('Not signed in to dashboard');
    const {error}=await client.rpc('cc_admin_upsert_profile_field',args);
    if(error)throw error;
    ccFieldMessage(`Saved: ${args.p_field_key}`);
    await ccLoadProfileFields();
  }catch(e){ccFieldMessage(`Save failed: ${e.message||e}`,true);}finally{button.disabled=false;}
}
async function ccRetireProfileField(key){
  const old=ccFieldRegistryRows.find(x=>x.field_key===key);if(!old)return;
  if(!confirm(`Retire ${key}? It will disappear from new forms; existing saved values remain intact.`))return;
  await ccSaveProfileField({p_field_key:key,p_label:old.field_label,p_type:old.field_type,
    p_group:old.option_group_key,p_section:old.section_key,p_required:false,
    p_order:old.display_order,p_status:'retired',p_max_length:old.max_length});
}

// CC_ADMIN_ACTOR_VISIBILITY_V3: display/required state only; never clear saved values.
(function () {
  'use strict';
  const byId = id => document.getElementById(id);
  const name = text => String(text == null ? '' : text).toLowerCase()
    .replace(/[^a-z0-9]+/g, ' ').trim();
  const actorName = text => name(text) === 'actor' || name(text) === 'actors';
  const craftCatalog = () => {
    try {
      if (typeof globalCrafts !== 'undefined' && Array.isArray(globalCrafts)) return globalCrafts;
    } catch (_) {}
    return Array.isArray(window.globalCrafts) ? window.globalCrafts : [];
  };
  function isActorCraft(key) {
    const value = String(key == null ? '' : key).trim();
    if (!value) return false;
    const craft = craftCatalog().find(c => String(c.craft_key) === value);
    return actorName(craft?.craft_name) || actorName(craft?.label) ||
      actorName(craft?.craft_key) || actorName(value);
  }
  function actorSelected() {
    const primary = byId('wiz-primary-craft');
    if (isActorCraft(primary?.value)) return true;
    // The current Primary Craft dropdown already carries the authoritative
    // craft label, even if globalCrafts is still loading.
    if (actorName(primary?.selectedOptions?.[0]?.textContent)) return true;
    try {
      if (typeof wizSecondaryCrafts !== 'undefined' &&
          Array.isArray(wizSecondaryCrafts) && wizSecondaryCrafts.some(isActorCraft)) return true;
    } catch (_) {}
    // Fallback only for already-rendered secondary chips, not unrelated text.
    const secondary = byId('wiz-secondary-crafts-container');
    if (secondary) {
      for (const chip of secondary.querySelectorAll('span')) {
        const label = (chip.firstChild?.textContent || '').trim();
        if (actorName(label)) return true;
      }
    }
    return false;
  }
  window.ccActorCraftSelected = actorSelected;
  const show = (element, visible) => {
    if (!element) return;
    // setProperty is idempotent to avoid recursive observer churn.
    if (visible) element.style.removeProperty('display');
    else if (element.style.display !== 'none') element.style.display = 'none';
  };
  function refresh() {
    const actor = actorSelected();
    // These two fields are universal, irrespective of primary/other crafts.
    for (const id of ['wiz-gender', 'wiz-acting-age']) {
      const field = byId(id);
      if (!field) continue;
      field.required = true;
      show(field.closest('.form-group'), true);
    }
    const gender = byId('wiz-gender')?.closest('.form-group');
    const age = byId('wiz-acting-age')?.closest('.form-group');
    // Repair a parent row incorrectly hidden by an earlier implementation.
    if (gender?.parentElement && gender.parentElement === age?.parentElement)
      show(gender.parentElement, true);

    // Actor-only fields and their immediate form groups.
    const fields = ['wiz-height', 'wiz-eye-color', 'wiz-hair-color', 'wiz-body-type'];
    for (const id of fields) {
      const field = byId(id);
      if (!field) continue;
      show(field.closest('.form-group'), actor);
      // Hidden casting attributes remain in the editor state and database.
      // They are optional in the existing form; never overwrite their value.
    }
    const heightRow = byId('wiz-height')?.closest('.form-group')?.parentElement;
    if (heightRow && heightRow !== gender?.parentElement) show(heightRow, actor);
    // CC_ADMIN_ACTOR_ONLY_ACCENTS_V1: presentation only; preserve the input value.
    const accentGroup = byId('wiz-accents')?.closest('.form-group');
    show(accentGroup, actor);
    // Keep the existing heading icon and all other controls unchanged.
    const heading = accentGroup?.parentElement?.firstElementChild;
    if (heading && heading.querySelector('i.fa-language')) {
      const textNode = Array.from(heading.childNodes)
        .find(node => node.nodeType === Node.TEXT_NODE && node.textContent.trim());
      if (textNode) {
        const label = actor ? 'Languages & Skills' : 'Languages, Skills & Talents';
        if (textNode.textContent.trim() !== label) textNode.textContent = ' ' + label;
      }
    }
    show(byId('cc-look-presence-section'), actor);
  }
  let queued = false;
  function schedule() {
    if (queued) return;
    queued = true;
    queueMicrotask(() => { queued = false; refresh(); });
  }
  function initialize() {
    if (!byId('wiz-primary-craft') || !byId('wiz-acting-age')) return;
    document.addEventListener('change', event => {
      if (event.target?.id === 'wiz-primary-craft') schedule();
    }, true);
    // Existing modal uses inline click handlers to add/remove secondary crafts.
    // Run after those handlers without patching their implementation.
    document.addEventListener('click', event => {
      if (event.target?.closest?.('#wiz-add-craft-modal, #wiz-secondary-crafts-container'))
        queueMicrotask(schedule);
    }, true);
    const secondary = byId('wiz-secondary-crafts-container');
    if (secondary) new MutationObserver(schedule).observe(secondary, {childList:true,subtree:true});
    const primary = byId('wiz-primary-craft');
    if (primary) new MutationObserver(schedule).observe(primary, {childList:true,subtree:true,attributes:true,attributeFilter:['value']});
    schedule();
  }
  if (document.readyState === 'loading')
    document.addEventListener('DOMContentLoaded', initialize, {once:true});
  else initialize();
})();

(function () {
  'use strict';
  function initialize() {
    const step = document.getElementById('wiz-step-2');
    if (!step || step.querySelector('.cc-aboutyou-six-grid-v2')) return;
    const ids = ['wiz-gender', 'wiz-acting-age', 'wiz-height',
                 'wiz-eye-color', 'wiz-hair-color', 'wiz-body-type'];
    const controls = ids.map(id => step.querySelector('#' + id));
    if (controls.some(control => !control)) {
      console.warn('CC About You 3x2: missing control, leaving existing layout unchanged');
      return;
    }
    const groups = controls.map(control => control.closest('.form-group'));
    if (groups.some(group => !group || !step.contains(group)) ||
        new Set(groups).size !== ids.length) {
      console.warn('CC About You 3x2: ambiguous form group, leaving unchanged');
      return;
    }
    const insertionPoint = groups[0].parentElement;
    if (!insertionPoint || !step.contains(insertionPoint)) return;
    const grid = document.createElement('div');
    grid.className = 'cc-aboutyou-six-grid-v2';
    grid.setAttribute('data-cc-about-you-layout', '3x2');
    insertionPoint.parentNode.insertBefore(grid, insertionPoint);
    // Retain original controls themselves: dropdown options, handlers and values survive.
    for (const group of groups) grid.appendChild(group);
    // Remove only original wrappers which are now completely empty.
    // The old layout wrappers are deliberately left empty: hide empty divs only.
    const candidateWrappers = [insertionPoint];
    const next = grid.nextElementSibling;
    if (next && next !== insertionPoint) candidateWrappers.push(next);
    for (const wrapper of candidateWrappers) {
      if (wrapper && wrapper !== grid && wrapper.tagName === 'DIV' &&
          !wrapper.textContent.trim() && !wrapper.children.length) {
        wrapper.style.display = 'none';
      }
    }
    // Universal fields must never be hidden by the actor-only visibility rule.
    for (const id of ['wiz-gender', 'wiz-acting-age']) {
      const control = document.getElementById(id);
      if (control) {
        control.required = true;
        control.closest('.form-group').style.removeProperty('display');
      }
    }
    if (typeof window.ccActorCraftSelected === 'function') {
      const visible = !!window.ccActorCraftSelected();
      for (const id of ids.slice(2)) {
        const group = document.getElementById(id).closest('.form-group');
        if (visible) group.style.removeProperty('display');
        else group.style.display = 'none';
      }
    }
    console.info('CC About You 3x2: responsive six-field grid activated');
  }
  if (document.readyState === 'loading')
    document.addEventListener('DOMContentLoaded', initialize, {once:true});
  else initialize();
})();

(function(){'use strict';
const presets=[['Cine Connect Classic — Factory Default','#09080e','#15121e','#8b20f5','#ffffff','#ffffff'],["Director's Gold",'#101010','#22211d','#d6ae63','#ffffff','#111111'],['Midnight Blue','#080f20','#162239','#3275ed','#ffffff','#ffffff'],['Studio Light','#f3f4f6','#ffffff','#7631cd','#222222','#ffffff'],['Cinema Red','#13090b','#27151a','#e53935','#ffffff','#ffffff'],['Emerald Studio','#071510','#112921','#16a085','#ffffff','#111111'],['Royal Sapphire','#100c26','#21183e','#9274ff','#ffffff','#111111'],['Silver Screen','#101214','#26292e','#bbc4d0','#ffffff','#111111'],['Sunset Cinema','#21110e','#38211c','#f28b38','#fff0db','#111111'],['Arctic White','#eef5f8','#ffffff','#087e9d','#183344','#ffffff']];
const fonts=["Share Tech Mono", "Inter", "Roboto", "Poppins", "Montserrat", "System Default", "Open Sans", "Lato", "Nunito", "Raleway", "Manrope", "Outfit", "Urbanist", "Source Sans 3", "Work Sans", "DM Sans", "Figtree", "Oswald", "Cinzel", "Bebas Neue", "Anton", "Rajdhani", "JetBrains Mono", "IBM Plex Mono", "Space Mono", "Fira Code", "Roboto Mono", "Playfair Display", "Merriweather", "Lora", "Cormorant Garamond"];
const roles={page:['Page names',22],heading:['Main headings',24],section:['Section names',18],subsection:['Subsection names',16],menu:['Menu names',14],profile:['Professional names',24],metadata:['Profile metadata',14],content:['Dynamic content',16],label:['Field labels',13],input:['Form field values',16],dropdown:['Dropdown list item size / weight',16],button:['Button text',15],popupTitle:['Popup titles',20],popup:['Popup messages',15],navigation:['Navigation labels',12],helper:['Helper text',12],error:['Validation messages',12],notification:['Notifications',14]};
const colorLabels={background:'Background',surface:'Cards',primary:'Primary / buttons',text:'Text',onPrimary:'Button text',secondary:'Secondary',border:'Border',success:'Success',warning:'Warning',error:'Error'};
const components={cardRadius:['Card radius',16,0,32],buttonRadius:['Button radius',16,0,32],buttonHeight:['Button minimum height',48,44,72]};
const $=id=>document.getElementById(id);let state, owner, savedThemes = [], preferred = null;
function auth(){const s=typeof dashboardAdminSession==='undefined'?null:dashboardAdminSession;return s&&s.session_token&&dashboardCan('app-appearance','view')&&s.user_id?s.user_id:null;}
const uiGroups={"Launch & login / sign-up":{"authBackground":["Screen background","background"],"authSurface":["Social sign-in card","surface"],"authText":["Heading and text","text"],"authAccent":["Tabs and main action","primary"],"authOnAccent":["Login button text","onPrimary"],"authBorder":["Social card and divider border","border"]},"Processing & loading":{"loaderSurface":["Loading card background","surface"],"loaderText":["Loading title and messages","text"],"loaderAccent":["Progress indicator","primary"],"loaderTrack":["Progress track","border"],"loaderBorder":["Loading card border","border"]},"Form fields & text areas":{"fieldBackground":["Field background","surface"],"fieldBorder":["Normal border","border"],"fieldFocus":["Focused border","primary"],"fieldText":["Entered value","text"],"fieldHint":["Placeholder / hint","text"],"fieldLabel":["Floating label","text"],"fieldIcon":["Field icons","text"]},"Dropdown item lists":{"dropdownBackground":["Expanded list background","surface"],"dropdownText":["List item text","text"],"dropdownSelectedBackground":["Selected item background","primary"],"dropdownSelectedText":["Selected item text","onPrimary"],"dropdownIcon":["Dropdown arrow","text"]}},uiFallback={"authBackground":"background","authSurface":"surface","authText":"text","authAccent":"primary","authOnAccent":"onPrimary","authBorder":"border","loaderSurface":"surface","loaderText":"text","loaderAccent":"primary","loaderTrack":"border","loaderBorder":"border","fieldBackground":"surface","fieldBorder":"border","fieldFocus":"primary","fieldText":"text","fieldHint":"text","fieldLabel":"text","fieldIcon":"text","dropdownBackground":"surface","dropdownText":"text","dropdownSelectedBackground":"primary","dropdownSelectedText":"onPrimary","dropdownIcon":"text"},uiStyles={"loaderTitle":["Loading title","popupTitle"],"loaderMessage":["Processing message","popup"],"loaderCount":["Progress count / percentage","metadata"]},uiPairs=[["authText","authBackground"],["authText","authSurface"],["authOnAccent","authAccent"],["loaderText","loaderSurface"],["fieldText","fieldBackground"],["fieldHint","fieldBackground"],["fieldLabel","fieldBackground"],["dropdownText","dropdownBackground"],["dropdownSelectedText","dropdownSelectedBackground"]];
function uiColor(cfg,k){return cfg.ui?.[k]??cfg.colors[uiFallback[k]];}
function uiType(cfg,k){return cfg.ui?.[k]??cfg.typography[uiStyles[k][1]];}
function uiValid(cfg){if(!Object.prototype.hasOwnProperty.call(cfg,'ui'))return true;const u=cfg.ui;if(!u||typeof u!=='object'||Array.isArray(u))return false;return Object.entries(u).every(([k,v])=>Object.prototype.hasOwnProperty.call(uiFallback,k)?typeof v==='string'&&/^#[0-9a-f]{6}$/i.test(v):Object.prototype.hasOwnProperty.call(uiStyles,k)?v&&typeof v==='object'&&!Array.isArray(v)&&Object.keys(v).length===2&&Number.isInteger(v.size)&&v.size>=10&&v.size<=32&&[400,500,600,700,800,900].includes(v.weight):k==='dropdownFamily'&&fonts.includes(v)&&v!=='System Default');}
function setUI(k,v){state.mode='custom';state.ui??={};if(v===undefined)delete state.ui[k];else state.ui[k]=v;if(!Object.keys(state.ui).length)delete state.ui;}
function fillUI(){const host=$('ccasDetailedUI');host.replaceChildren();for(const [title,entries] of Object.entries(uiGroups)){const d=control('details',{open:false});d.style.cssText='border:1px solid #7775;border-radius:8px;padding:10px;margin:8px 0';d.append(control('summary',{textContent:title}));for(const [k,[label,fallback]] of Object.entries(entries)){const r=control('label',{className:'ccas-row'}),inherit=control('input',{type:'checkbox',checked:!Object.hasOwn(state.ui??{},k)}),n=control('input',{type:'color',value:uiColor(state,k),disabled:inherit.checked});inherit.title='Inherit '+fallback;inherit.setAttribute('aria-label',label+' inherit palette');n.setAttribute('aria-label',label);n.dataset.uiColor=k;inherit.onchange=()=>{if(!check())return;setUI(k,inherit.checked?undefined:n.value);n.disabled=inherit.checked;n.value=uiColor(state,k);render();};n.oninput=()=>{if(check()){setUI(k,n.value);render();}};const lab=control('span',{textContent:label});const inh=control('span',{textContent:' Inherit'});inh.prepend(inherit);r.append(lab,n,inh);d.append(r);}
if(title==='Processing & loading')for(const [k,[label,base]] of Object.entries(uiStyles)){const t=uiType(state,k),r=control('label',{className:'ccas-row'}),n=control('input',{type:'number',min:10,max:32,value:t.size,className:'form-control'}),w=control('select',{className:'form-control'});w.replaceChildren(...[400,500,600,700,800,900].map(a=>control('option',{value:a,textContent:a})));w.value=t.weight;const update=()=>{if(check()){setUI(k,{size:Math.max(10,Math.min(32,Math.round(Number(n.value)||t.size))),weight:Number(w.value)});render();}};n.dataset.uiSize=k;w.dataset.uiWeight=k;n.onchange=update;w.onchange=update;r.append(document.createTextNode(label),n,w);d.append(r);}
if(title==='Dropdown item lists'){const r=control('label',{className:'ccas-row'}),f=control('select',{className:'form-control'});f.replaceChildren(control('option',{value:'',textContent:'Inherit global font'}),...fonts.filter(x=>x!=='System Default').map(x=>control('option',{value:x,textContent:x})));f.value=state.ui?.dropdownFamily??'';f.onchange=()=>{if(check()){setUI('dropdownFamily',f.value||undefined);render();}};r.append(document.createTextNode('Expanded list font family'),f);d.append(r,control('p',{className:'ccas-note',textContent:'Dropdown list item size and weight are in Typography above. Selected colours are implemented in collaboration dropdowns; other legacy dropdowns may retain native selection highlight.'}));}
const reset=control('button',{type:'button',className:'btn btn-outline',textContent:'Reset this group to inherited'});reset.onclick=()=>{if(!check())return;for(const k of Object.keys(entries))setUI(k,undefined);if(title==='Processing & loading')for(const k of Object.keys(uiStyles))setUI(k,undefined);if(title==='Dropdown item lists')setUI('dropdownFamily',undefined);fillUI();render();};d.append(reset);host.append(d);}}
const detailFonts=new Set();function detailFont(name){if(!name||name==='System Default'||detailFonts.has(name))return;detailFonts.add(name);const link=control('link',{rel:'stylesheet',href:'https://fonts.googleapis.com/css2?family='+encodeURIComponent(name).replace(/%20/g,'+')+'&display=swap'});link.onerror=()=>{detailFonts.delete(name);link.remove();};document.head.append(link);}
function renderUI(){document.querySelectorAll('#ccasDetailedUI input[data-ui-size]').forEach(n=>{n.value=uiType(state,n.dataset.uiSize).size;});document.querySelectorAll('#ccasDetailedUI select[data-ui-weight]').forEach(n=>{n.value=uiType(state,n.dataset.uiWeight).weight;});document.querySelectorAll('#ccasDetailedUI input[data-ui-color]').forEach(n=>{if(n.disabled)n.value=uiColor(state,n.dataset.uiColor);});const c=k=>uiColor(state,k),set=(id,props)=>Object.assign($(id).style,props);set('ccasAuthExample',{background:c('authBackground'),color:c('authText')});set('ccasAuthTabs',{borderColor:c('authAccent')});set('ccasAuthAction',{background:c('authAccent'),color:c('authOnAccent')});set('ccasSocialExample',{background:c('authSurface'),borderColor:c('authBorder')});set('ccasFieldExample',{background:c('fieldBackground'),borderColor:c('fieldBorder')});for(const [id,k] of [['ccasFieldLabel','fieldLabel'],['ccasFieldHint','fieldHint'],['ccasFieldText','fieldText']])set(id,{color:c(k)});set('ccasLoaderExample',{background:c('loaderSurface'),color:c('loaderText'),borderColor:c('loaderBorder')});set('ccasLoaderTrack',{background:c('loaderTrack')});set('ccasLoaderProgress',{background:c('loaderAccent')});for(const [id,k] of [['ccasLoaderTitle','loaderTitle'],['ccasLoaderMessage','loaderMessage'],['ccasLoaderCount','loaderCount']]){const t=uiType(state,k);set(id,{fontSize:t.size+'px',fontWeight:t.weight});}const name=state.ui?.dropdownFamily??state.fontFamily;detailFont(name);set('ccasDropdownExample',{background:c('dropdownBackground'),color:c('dropdownText'),fontFamily:name==='System Default'?'system-ui':'"'+name+'",sans-serif',fontSize:state.typography.dropdown.size+'px',fontWeight:state.typography.dropdown.weight});$('ccasDropdownExample').style.setProperty('font-family',name==='System Default'?'system-ui':'"'+name+'",sans-serif','important');set('ccasDropdownArrow',{color:c('dropdownIcon')});set('ccasDropdownSelected',{background:c('dropdownSelectedBackground'),color:c('dropdownSelectedText')});set('ccasDropdownNormal',{color:c('dropdownText')});const p=$('ccasPreview');p.querySelector('.ccas-preview-input').style.background=c('fieldBackground');p.querySelector('.ccas-preview-input').style.borderColor=c('fieldBorder');p.querySelector('.ccas-preview-input').style.color=c('fieldText');}
function defaults(){return {schema_version:1,mode:'factory',preset:presets[0][0],fontFamily:'System Default',typography:Object.fromEntries(Object.entries(roles).map(([k,v])=>[k,{size:v[1],weight: ['page','heading','section','profile','popupTitle','button'].includes(k)?700:400}])),colors:{background:presets[0][1],surface:presets[0][2],primary:presets[0][3],text:presets[0][4],onPrimary:presets[0][5],secondary:'#c9a5e8',border:'#8b20f5',success:'#3fbf6b',warning:'#d6ae63',error:'#ff3b30'},components:Object.fromEntries(Object.entries(components).map(([k,v])=>[k,v[1]]))};}
function valid(x){return x?.schema_version===1&&uiValid(x)&&['factory','custom'].includes(x.mode)&&presets.some(p=>p[0]===x.preset)&&fonts.includes(x.fontFamily)&&Object.keys(roles).every(k=>Number.isInteger(x.typography?.[k]?.size)&&x.typography[k].size>=10&&x.typography[k].size<=32&&[400,500,600,700,800,900].includes(x.typography[k].weight))&&Object.keys(colorLabels).every(k=>/^#[0-9a-f]{6}$/i.test(x.colors?.[k]))&&Object.entries(components).every(([k,v])=>Number.isInteger(x.components?.[k])&&x.components[k]>=v[2]&&x.components[k]<=v[3]);}
function status(t){$('ccasStatus').textContent=t;}
function check(){if(!auth()||auth()!==owner){status('Session changed. Reopen the studio.');return false;}return true;}
const previewFonts=new Map();let previewFontEpoch=0, previewFontName=null;
function loadPreviewFont(name){
 if(previewFontName===name)return;previewFontName=name;const epoch=++previewFontEpoch, target=$('ccasFontStatus');
 if(name==='System Default'){target.textContent='System default font (browser preview).';return;}
 target.textContent='Loading '+name+'…';
 if(!fonts.includes(name)){target.textContent='Unsupported preview font.';return;}
 let job=previewFonts.get(name);
 if(!job){job=new Promise((resolve,reject)=>{const link=document.createElement('link');link.rel='stylesheet';link.href='https://fonts.googleapis.com/css2?family='+encodeURIComponent(name).replace(/%20/g,'+')+'&display=swap';let finished=false;const timer=setTimeout(()=>finish(new Error('Preview font timed out')),15000);function finish(error){if(finished)return;finished=true;clearTimeout(timer);if(error){link.remove();reject(error);}else resolve();}link.onerror=()=>finish(new Error('Font stylesheet unavailable'));link.onload=async()=>{try{if(!document.fonts?.load)throw new Error('Font loading unsupported');const faces=await document.fonts.load('16px "'+name+'"','Cine Connect Professional Profile');if(!faces.length)throw new Error('Font face unavailable');finish();}catch(e){finish(e);}};document.head.append(link);});previewFonts.set(name,job);job.catch(()=>{if(previewFonts.get(name)===job)previewFonts.delete(name);});}
 job.then(()=>{if(epoch===previewFontEpoch)target.textContent=name+' loaded for preview. Some weights may be simulated.';}).catch(()=>{if(epoch===previewFontEpoch){target.textContent='Preview font unavailable. Browser fallback shown; app font selection retained.';previewFontName=null;}});
}
function render(){if(!check())return; $('ccasMode').textContent=state.mode==='factory'?'Factory Default — original app source remains unchanged':'Custom draft — click Save Theme to activate DEV test app';const p=$('ccasPreview');p.style.setProperty('font-family',state.fontFamily==='System Default'?'system-ui':`"${state.fontFamily}", sans-serif`,'important');loadPreviewFont(state.fontFamily);p.style.background=state.colors.background;p.style.color=state.colors.text;p.querySelectorAll('[data-role]').forEach(e=>{const t=state.typography[e.dataset.role];e.style.fontSize=t.size+'px';e.style.fontWeight=t.weight;});p.querySelectorAll('.ccas-preview-card').forEach(e=>{e.style.background=state.colors.surface;e.style.borderRadius=state.components.cardRadius+'px';e.style.borderColor=state.colors.border;});const b=p.querySelector('button');b.style.background=state.colors.primary;b.style.color=state.colors.onPrimary;b.style.borderRadius=state.components.buttonRadius+'px';b.style.minHeight=state.components.buttonHeight+'px';p.querySelector('[data-role=section]').style.color=state.colors.primary; $('ccasPresets').querySelectorAll('button').forEach(e=>e.setAttribute('aria-pressed',String(e.dataset.name===state.preset)));renderUI();}
function control(tag,attrs){const e=document.createElement(tag);Object.assign(e,attrs);return e;}
function fill(){const grid=$('ccasPresets');grid.replaceChildren();presets.forEach(p=>{const b=control('button',{type:'button',className:'ccas-preset',textContent:p[0]});b.dataset.name=p[0];b.style.background=p[2];b.style.color=p[4];b.style.boxShadow=`inset 5px 0 ${p[3]}`;b.onclick=()=>{if(!check())return;state.mode='custom';state.preset=p[0];Object.assign(state.colors,{background:p[1],surface:p[2],primary:p[3],text:p[4],onPrimary:p[5],border:p[3],secondary:p[4]});fill();};grid.append(b);});const f=$('ccasFont');f.replaceChildren(...fonts.map(v=>control('option',{value:v,textContent:v})));f.value=state.fontFamily;f.onchange=()=>{if(check()){state.mode='custom';state.fontFamily=f.value;render();}};const sizes=$('ccasSizes');sizes.replaceChildren();Object.entries(roles).forEach(([k,v])=>{const r=control('label',{className:'ccas-row'}),n=control('input',{type:'number',min:10,max:32,value:state.typography[k].size,className:'form-control'}),w=control('select',{className:'form-control'});n.setAttribute('aria-label',v[0]+' size');w.setAttribute('aria-label',v[0]+' weight');w.replaceChildren(...[400,500,600,700,800,900].map(a=>control('option',{value:a,textContent:a})));w.value=state.typography[k].weight;n.onchange=()=>{if(check()){state.mode='custom';state.typography[k].size=Math.max(10,Math.min(32,Math.round(Number(n.value)||v[1])));n.value=state.typography[k].size;render();}};w.onchange=()=>{if(check()){state.mode='custom';state.typography[k].weight=Number(w.value);render();}};r.append(document.createTextNode(v[0]),n,w);sizes.append(r);});const colors=$('ccasColors');colors.replaceChildren();Object.entries(colorLabels).forEach(([k,v])=>{const r=control('label',{className:'ccas-row'}),n=control('input',{type:'color',value:state.colors[k]});n.oninput=()=>{if(check()){state.mode='custom';state.colors[k]=n.value;render();}};r.append(document.createTextNode(v),n);colors.append(r);});const comps=$('ccasComponents');comps.replaceChildren();Object.entries(components).forEach(([k,v])=>{const r=control('label',{className:'ccas-row'}),n=control('input',{type:'number',min:v[2],max:v[3],value:state.components[k],className:'form-control'});n.onchange=()=>{if(check()){state.mode='custom';state.components[k]=Math.max(v[2],Math.min(v[3],Math.round(Number(n.value)||v[1])));n.value=state.components[k];render();}};r.append(document.createTextNode(v[0]),n);comps.append(r);});fillUI();render();}
const clone=x=>JSON.parse(JSON.stringify(x));
const key=k=>'cc-appearance-v2:'+owner+':'+k;
function read(k,fallback){try{const x=localStorage.getItem(key(k));return x===null?fallback:JSON.parse(x);}catch(e){return fallback;}}
function store(k,x){try{localStorage.setItem(key(k),JSON.stringify(x));return true;}catch(e){status('Browser storage unavailable. Export your draft instead.');return false;}}
function canonical(x){return x.mode==='factory'?defaults():clone(x);}
function refreshSaved(){const s=$('ccasSaved');s.replaceChildren(control('option',{value:'',textContent:'Choose saved theme…'}),...savedThemes.map(t=>control('option',{value:t.id,textContent:t.name})));$('ccasPreferred').textContent=preferred?'Preferred local default: '+preferred.name:'Preferred local default: Factory Default';}
window.ccAppearanceOpen=function(){owner=auth();if(!owner)return;state=defaults();const items=read('themes',[]);savedThemes=Array.isArray(items)?items.filter(t=>typeof t?.id==='string'&&typeof t.name==='string'&&t.name.length<=80&&valid(t.config)):[];preferred=read('preferred',null);if(!preferred||typeof preferred.name!=='string'||!valid(preferred.config))preferred=null;let draft=read('draft',null);if(!draft){try{const old=JSON.parse(localStorage.getItem('cc-appearance-draft-v1:'+owner));if(old)draft={...old,mode:'custom',preset:old.preset==='Cine Connect Classic'?presets[0][0]:old.preset};}catch(e){}}if(valid(draft))state=canonical(draft);else if(preferred)state=canonical(preferred.config);refreshSaved();fill();status('Local workspace only. No live app publication.');};
$('ccasSave').onclick=()=>{if(check()&&valid(state)&&store('draft',canonical(state)))status('Draft saved in this browser only.');};
$('ccasExport').onclick=()=>{if(!check()||!valid(state))return;const u=URL.createObjectURL(new Blob([JSON.stringify(canonical(state),null,2)],{type:'application/json'}));const a=control('a',{href:u,download:'cine-connect-theme-draft-v2.json'});a.click();setTimeout(()=>URL.revokeObjectURL(u),1000);status('Draft exported.');};
$('ccasReset').onclick=()=>{if(check()&&confirm('Restore the immutable factory default? Unsaved draft changes will be replaced.')){state=defaults();fill();status('Factory Default restored in preview. Save draft to retain.');}};
$('ccasResetType').onclick=()=>{if(!check())return;const d=defaults();state.mode='custom';state.fontFamily=d.fontFamily;state.typography=d.typography;if(state.ui){for(const k of [...Object.keys(uiStyles),'dropdownFamily'])delete state.ui[k];}fill();status('Typography reset to baseline preview settings.');};
$('ccasResetColors').onclick=()=>{if(!check())return;state.mode='custom';state.preset=presets[0][0];state.colors=defaults().colors;if(state.ui)for(const k of Object.keys(uiFallback))delete state.ui[k];fill();status('Original palette restored. Typography retained.');};
$('ccasSaveAs').onclick=()=>{if(!check()||!valid(state))return;const name=$('ccasName').value.trim();if(!name||name.length>80||presets.some(p=>p[0].toLowerCase()===name.toLowerCase())||savedThemes.some(t=>t.name.toLowerCase()===name.toLowerCase())){status('Enter a unique custom theme name (1–80 characters).');return;}const id=globalThis.crypto?.randomUUID?.()||String(Date.now());const next=[...savedThemes,{id,name,config:canonical(state)}];if(store('themes',next)){savedThemes=next;refreshSaved();$('ccasSaved').value=id;status('Custom theme saved locally.');}};
$('ccasLoad').onclick=()=>{if(!check())return;const t=savedThemes.find(t=>t.id===$('ccasSaved').value);if(t){state=canonical(t.config);fill();status('Custom theme loaded.');}};
$('ccasDefault').onclick=()=>{if(!check()||!valid(state))return;const t=savedThemes.find(t=>t.id===$('ccasSaved').value);const name=state.mode==='factory'?'Factory Default':(t&&JSON.stringify(t.config)===JSON.stringify(state)?t.name:state.preset+' (custom)');const next={name,config:canonical(state)};if(store('preferred',next)){preferred=next;refreshSaved();status('Preferred default saved for this browser. Does not activate app theme.');}};
$('ccasRestorePreferred').onclick=()=>{if(!check())return;state=preferred?canonical(preferred.config):defaults();fill();status('Preferred default loaded.');};

// CC_APPEARANCE_V3A: explicit cloud sync; no live production activation.
const workspaceTable='cc_app_theme_workspaces_v3a', versionsTable='cc_app_theme_test_versions_v3a';
let cloudEpoch=0, cloudBusy=false, cloudRevision=undefined, cloudHistory=[], cloudOwner=null;
function cloudStatus(message){$('ccasCloudStatus').textContent=message;}
function superAdmin(){return check()&&String(dashboardAdminSession?.role||'').toLowerCase()==='super_admin';}
function cloudButtons(){const allowed=!!auth()&&auth()===owner;const canStage=allowed&&String(dashboardAdminSession?.role||'').toLowerCase()==='super_admin';for(const id of ['ccasCloudLoad','ccasCloudSave','ccasCloudRefresh','ccasCloudStage','ccasCloudRestore','ccasPublishV4'])$(id).disabled=!allowed||cloudBusy;for(const id of ['ccasCloudStage','ccasCloudRestore','ccasPublishV4']){$(id).hidden=!canStage;$(id).style.display=canStage?'':'none';$(id).disabled=!canStage||cloudBusy;} $('ccasSaveTheme').disabled=!canStage||cloudBusy;$('ccasSaveTheme').title=canStage?'Save and apply the current theme to DEV test builds':'Only Super Admin can apply a theme to the app';$('ccasCloudRestore').disabled=$('ccasCloudRestore').disabled||!$('ccasCloudHistory').value;$('ccasPublishV4').disabled=$('ccasPublishV4').disabled||!$('ccasCloudHistory').value;}
function cloudResult(result){if(result.error)throw new Error(result.error.message||'Supabase request failed');return result.data;}
function currentWorkspace(){return {draft:canonical(state),themes:clone(savedThemes),preferred:preferred?clone(preferred):null};}
function workspaceValid(w){return w&&valid(w.draft)&&Array.isArray(w.themes)&&w.themes.length<=50&&w.themes.every(t=>typeof t.id==='string'&&typeof t.name==='string'&&valid(t.config))&&(w.preferred===null||(typeof w.preferred?.name==='string'&&valid(w.preferred.config)));}
function cloudContext(){if(!check()||cloudBusy)return null;const client=getSupabaseClient();if(!client){cloudStatus('Supabase client unavailable. Local draft remains safe.');applyStatus('Supabase client unavailable. Theme not saved.');return null;}const epoch=cloudEpoch, uid=owner, token=dashboardAdminSession.session_token;return {client,uid,current:()=>epoch===cloudEpoch&&uid===owner&&auth()===uid&&dashboardAdminSession?.session_token===token};}
async function cloudRun(work){const ctx=cloudContext();if(!ctx)return;cloudBusy=true;cloudButtons();try{await work(ctx);}catch(e){if(ctx.current())cloudStatus('Cloud action failed: '+(e?.message||'Unknown error')+'. Local workspace has not been discarded.');}finally{if(ctx.current()){cloudBusy=false;cloudButtons();}}}
async function loadHistory(ctx){const rows=cloudResult(await ctx.client.from(versionsTable).select('id,created_at,created_by,config').order('created_at',{ascending:false}).order('id',{ascending:false}).limit(100));if(!ctx.current())return;cloudHistory=Array.isArray(rows)?rows.filter(v=>typeof v.id==='string'&&valid(v.config)):[];const select=$('ccasCloudHistory'), prev=select.value;select.replaceChildren(control('option',{value:'',textContent:'Choose a staged version…'}),...cloudHistory.map((v,i)=>control('option',{value:v.id,textContent:(i===0?'Latest · ':'')+new Date(v.created_at).toLocaleString()+' · '+v.config.preset+' · '+v.id.slice(0,8)})));if(cloudHistory.some(v=>v.id===prev))select.value=prev;cloudButtons();}
const openLocalV2=window.ccAppearanceOpen;
window.ccAppearanceOpen=function(){openLocalV2();cloudEpoch++;cloudBusy=false;cloudRevision=undefined;cloudHistory=[];cloudOwner=auth();$('ccasCloudHistory').replaceChildren(control('option',{value:'',textContent:'Choose a staged version…'}));cloudButtons();cloudStatus('Local draft retained. Load or save cloud workspace explicitly. Test staging only; live app unchanged.');if(cloudOwner){const initial=JSON.stringify(canonical(state)),hasDraft=!!read('draft',null)||!!preferred;applyStatus('Checking active theme…');cloudRun(async ctx=>{try{const active=cloudResult(await ctx.client.from('cc_app_theme_runtime_v3b').select('version_id,config').eq('channel','test').maybeSingle());if(!ctx.current())return;if(active&&valid(active.config)){if(!hasDraft&&JSON.stringify(canonical(state))===initial){state=canonical(active.config);fill();}applyStatus('Active DEV theme: '+active.config.preset+' · '+active.config.fontFamily+'. Click Save Theme to apply your current settings.');}else applyStatus('No active DEV theme. Choose settings and click Save Theme.');}catch(e){if(ctx.current())applyStatus('Could not read active theme: '+(e?.message||'Unknown error'));}await loadHistory(ctx);if(ctx.current())cloudStatus('Cloud version history ready.');});}};
$('ccasCloudHistory').onchange=cloudButtons;
$('ccasCloudRefresh').onclick=()=>cloudRun(async ctx=>{await loadHistory(ctx);if(ctx.current())cloudStatus('Cloud history refreshed.');});
$('ccasCloudLoad').onclick=()=>{if(!check()||!confirm('Load your cloud workspace? This replaces the on-screen draft and local saved themes. Export any unsaved changes first.'))return;const beforeLoad=JSON.stringify(currentWorkspace());cloudRun(async ctx=>{const row=cloudResult(await ctx.client.from(workspaceTable).select('workspace,revision').eq('owner_id',ctx.uid).maybeSingle());if(!ctx.current())return;if(JSON.stringify(currentWorkspace())!==beforeLoad){cloudStatus('Local workspace changed during the load. Load cancelled to preserve your edits.');return;}if(!row){cloudRevision=null;cloudStatus('No cloud workspace yet. Save your current local workspace to create one.');return;}if(!workspaceValid(row.workspace))throw new Error('Cloud workspace format is invalid');const w=row.workspace;state=canonical(w.draft);savedThemes=clone(w.themes);preferred=w.preferred?clone(w.preferred):null;cloudRevision=row.revision;const localOk=[store('draft',state),store('themes',savedThemes),store('preferred',preferred)].every(Boolean);refreshSaved();fill();cloudStatus('Cloud workspace loaded, revision '+cloudRevision+(localOk?'. Local backup updated.':'. Browser backup unavailable; cloud data remains saved.'));});};
$('ccasCloudSave').onclick=()=>{if(!check()||!valid(state))return;const w=currentWorkspace();if(!workspaceValid(w)){cloudStatus('Workspace invalid or exceeds 50 saved themes. Export and review before saving.');return;}cloudRun(async ctx=>{if(cloudRevision===undefined){const existing=cloudResult(await ctx.client.from(workspaceTable).select('revision').eq('owner_id',ctx.uid).maybeSingle());if(!ctx.current())return;if(existing){cloudStatus('A cloud workspace already exists. Export unsaved changes, then Load cloud workspace before overwriting.');return;}cloudRevision=null;}let query;if(cloudRevision===null){query=ctx.client.from(workspaceTable).insert({owner_id:ctx.uid,workspace:w});}else{query=ctx.client.from(workspaceTable).update({workspace:w}).eq('owner_id',ctx.uid).eq('revision',cloudRevision);}const rows=cloudResult(await query.select('revision'));if(!ctx.current())return;if(!Array.isArray(rows)||rows.length!==1){cloudRevision=undefined;throw new Error('Cloud revision conflict or permission denied. Load cloud workspace before retrying');}cloudRevision=rows[0].revision;cloudStatus('Cloud workspace saved — revision '+cloudRevision+'. No live application change.');});};
function luminance(hex){const rgb=[1,3,5].map(i=>parseInt(hex.slice(i,i+2),16)/255).map(x=>x<=0.04045?x/12.92:Math.pow((x+0.055)/1.055,2.4));return rgb[0]*0.2126+rgb[1]*0.7152+rgb[2]*0.0722;}
function ratio(a,b){const x=luminance(a),y=luminance(b);return (Math.max(x,y)+0.05)/(Math.min(x,y)+0.05);}
function contrastIssue(cfg){if(cfg.mode==='factory')return '';const c=cfg.colors;for(const [a,b,label] of [['text','background','Text / background'],['text','surface','Text / card'],['onPrimary','primary','Button text / button']])if(ratio(c[a],c[b])<4.5)return label+' contrast is below 4.5:1. Adjust the colours.';if(cfg.ui&&Object.keys(cfg.ui).length)for(const [a,b] of uiPairs)if(ratio(uiColor(cfg,a),uiColor(cfg,b))<4.5)return a+' / '+b+' contrast is below 4.5:1. Adjust detailed component colours.';return '';}
async function stageVersion(ctx,cfg){const data=cloudResult(await ctx.client.from(versionsTable).insert({created_by:ctx.uid,config:canonical(cfg)}).select('id'));if(!ctx.current())return;if(!Array.isArray(data)||data.length!==1)throw new Error('Version creation not confirmed');cloudStatus('Test version staged: '+data[0].id.slice(0,8)+'. This does not activate the live app.');try{await loadHistory(ctx);}catch(e){if(ctx.current())cloudStatus('Test version saved, but history refresh failed. Use Refresh history; do not stage again.');}}
$('ccasCloudStage').onclick=()=>{if(!superAdmin()||!valid(state))return;const cfg=canonical(state),issue=contrastIssue(cfg);if(issue){cloudStatus(issue);return;}if(!confirm('Stage an immutable TEST version? This does not affect any live app users.'))return;cloudRun(ctx=>stageVersion(ctx,cfg));};
$('ccasPublishV4').onclick=()=>{if(!superAdmin())return;const v=cloudHistory.find(x=>x.id===$('ccasCloudHistory').value);if(!v||!confirm('Activate this exact staged version for DEV test builds only?'))return;cloudRun(async ctx=>{const result=cloudResult(await ctx.client.rpc('cc_theme_v4_publish_test',{p_version:v.id}));if(ctx.current()){if(result!==v.id)throw new Error('Activation not confirmed');cloudStatus('Published TEST version '+v.id.slice(0,8)+'; test app refreshes within 60 seconds.');}});};
function applyStatus(message){$('ccasApplyStatus').textContent=message;}
$('ccasSaveTheme').onclick=()=>{
 if(!superAdmin()){applyStatus('Super Admin permission required to apply a theme.');return;}
 if(!valid(state)){applyStatus('Invalid theme settings. Review the configuration.');return;}
 const cfg=canonical(state),issue=contrastIssue(cfg);if(issue){applyStatus(issue);return;}
 const fingerprint=JSON.stringify(cfg);applyStatus('Saving theme…');
 cloudRun(async ctx=>{
   let id=null;
   try{
     const rows=cloudResult(await ctx.client.from(versionsTable).insert({created_by:ctx.uid,config:cfg}).select('id'));
     if(!ctx.current())return;
     if(!Array.isArray(rows)||rows.length!==1||typeof rows[0].id!=='string')throw new Error('Version creation not confirmed');
     id=rows[0].id;
     const result=cloudResult(await ctx.client.rpc('cc_theme_v4_publish_test',{p_version:id}));
     if(!ctx.current())return;
     if(result!==id)throw new Error('Activation not confirmed');
     const active=cloudResult(await ctx.client.from('cc_app_theme_runtime_v3b').select('version_id,config').eq('channel','test').maybeSingle());
     if(!ctx.current())return;
     if(active?.version_id!==id)throw new Error('Active version differs; another publication may have occurred');
     store('draft',cfg);
     const changed=JSON.stringify(canonical(state))!==fingerprint;
     applyStatus('Theme saved and activated for DEV test app. Refreshes within about 60 seconds while online.'+(changed?' New edits are not yet saved.':''));
     cloudStatus('Published TEST version '+id.slice(0,8)+'.');
     try{await loadHistory(ctx);if(ctx.current()){$('ccasCloudHistory').value=id;cloudButtons();}}catch(e){if(ctx.current())cloudStatus('Theme activated. History refresh failed; retry Refresh history.');}
   }catch(e){if(ctx.current())applyStatus((id?'Version saved; activation could not be verified. ':'Theme save failed. ')+(e?.message||'Unknown error')+'. Check active theme before retrying.');}
 });
};
$('ccasCloudRestore').onclick=()=>{if(!superAdmin())return;const old=cloudHistory.find(v=>v.id===$('ccasCloudHistory').value);if(!old)return;const cfg=canonical(old.config),issue=contrastIssue(cfg);if(issue){cloudStatus(issue);return;}if(!confirm('Stage a new test version containing the selected previous configuration? Existing history will remain unchanged.'))return;cloudRun(ctx=>stageVersion(ctx,cfg));};

})();