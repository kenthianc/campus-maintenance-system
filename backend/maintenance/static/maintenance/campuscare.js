(() => {
  const dialogTriggers = new WeakMap();
  const pendingForms = new Map();

  document.addEventListener('click', (event) => {
    const opener = event.target.closest('[data-modal-open]');
    if (opener) {
      const dialog = document.getElementById(opener.dataset.modalOpen);
      if (!dialog.open) {
        dialogTriggers.set(dialog, opener);
        dialog.showModal();
      }
      return;
    }
    if (event.target.closest('[data-modal-close]')) event.target.closest('dialog').close();
  });

  document.addEventListener('close', (event) => {
    if (event.target.matches('.cc-modal')) dialogTriggers.get(event.target)?.focus();
  }, true);

  const reopenedDialog = document.querySelector('[data-modal-reopen]');
  if (reopenedDialog) {
    const trigger = document.querySelector(`[data-modal-open="${reopenedDialog.id}"]`) ?? document.querySelector('.cc-back');
    dialogTriggers.set(reopenedDialog, trigger);
    reopenedDialog.showModal();
  } else {
    document.querySelector('[data-form-errors]')?.focus();
  }

  document.addEventListener('submit', (event) => {
    const form = event.target;
    if (!form.matches('[data-pending-text]')) return;
    if (pendingForms.has(form)) {
      event.preventDefault();
      return;
    }
    const button = event.submitter ?? form.querySelector('button[type="submit"]');
    pendingForms.set(form, { button, label: button.textContent });
    form.setAttribute('aria-busy', 'true');
    button.textContent = form.dataset.pendingText;
    button.disabled = true;
  });

  window.addEventListener('pageshow', () => {
    for (const [form, { button, label }] of pendingForms) {
      form.removeAttribute('aria-busy');
      button.textContent = label;
      button.disabled = false;
    }
    pendingForms.clear();
  });

  for (const actions of document.querySelectorAll('.cc-action-group')) {
    actions.addEventListener('pointerleave', () => delete actions.dataset.tooltipDismissed);
    actions.addEventListener('focusout', () => delete actions.dataset.tooltipDismissed);
  }
  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape') {
      for (const actions of document.querySelectorAll('.cc-action-group:is(:hover, :focus-within)')) {
        actions.dataset.tooltipDismissed = '';
      }
    }
  });
})();
