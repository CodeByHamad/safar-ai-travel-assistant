{{flutter_js}}
{{flutter_build_config}}

function showStartupError() {
  const status = document.getElementById('safar-loading-status');
  if (status) status.textContent = 'Safar could not load. Check your connection and try again.';
  const retry = document.getElementById('safar-retry');
  if (retry) retry.hidden = false;
}

const startupTimeout = window.setTimeout(showStartupError, 60000);
window.addEventListener('flutter-first-frame', function () {
  window.clearTimeout(startupTimeout);
  document.getElementById('safar-loading')?.remove();
}, { once: true });

_flutter.loader.load({
  onEntrypointLoaded: async function (engineInitializer) {
    try {
      const appRunner = await engineInitializer.initializeEngine();
      await appRunner.runApp();
    } catch (_) {
      showStartupError();
    }
  },
}).catch(showStartupError);
