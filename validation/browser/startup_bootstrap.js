(() => {
  const flow = document.getElementById('rb-complete-flow');
  const open = () => flow.dispatchEvent(new CustomEvent('rb-onboarding-finished', {
    detail: {
      role: 'owner', planReady: true, configurationReady: true,
      zones: [], boxes: [], deferred: true,
    },
  }));
  document.getElementById('rb-startup-preview-tools').addEventListener('click', event => {
    const button = event.target.closest('button');
    if (!button || flow.dataset.phase === 'loading') return;
    if (button.dataset.preview === 'reopen') open();
    if (button.dataset.preview === 'setup') {
      document.getElementById('rb-setup-host').hidden = false;
      document.getElementById('rb-dashboard-host').hidden = true;
      document.getElementById('rb-launch-wait').hidden = true;
      flow.dataset.phase = 'setup';
      document.getElementById('rb-setup-host').scrollIntoView({block: 'start'});
    }
  });
  requestAnimationFrame(open);
})();
