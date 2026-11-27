import { html, LitElement } from 'lit'
import { customElement, property, query, state } from 'lit/decorators.js'
import { live } from 'lit/directives/live.js'
import adminStyles from '../css/admin.lit.scss';

type WebHook = {
  id?: number;
  description: string;
  url: string;
}

@customElement('web-hooks')
class WebHooksElement extends LitElement {

  static styles = adminStyles;

  @property({type: Array, attribute: 'web-hooks'})
  webHooks: Array<WebHook> = [];

  @state()
  webHook: WebHook = null;

  @state()
  errors: Array<string> = [];

  @state()
  saving: boolean = false;

  @query("dialog")
  dialog: HTMLDialogElement;

  private onSaved = () => {
    this.saving = false;
    this.errors = [];
    this.dialog?.close();
  };

  private onError = (evt: CustomEvent) => {
    this.saving = false;
    this.errors = evt.detail?.errors || ['Something went wrong. Please try again.'];
  };

  connectedCallback() {
    super.connectedCallback();
    window.addEventListener("phx:saved-web-hook", this.onSaved);
    window.addEventListener("phx:web-hook-error", this.onError);
  }

  disconnectedCallback() {
    window.removeEventListener("phx:saved-web-hook", this.onSaved);
    window.removeEventListener("phx:web-hook-error", this.onError);
    super.disconnectedCallback();
  }

  render() {
    const editing = this.webHook?.id !== undefined;
    return html`
      <section class="panel">
        <div class="panel__header">
          <h3><span class="material-icons" aria-hidden="true">webhook</span> Webhooks</h3>
          <p>Send each submission as JSON to another service, like Zapier, Slack or your own API.</p>
        </div>

        ${this.webHooks.length > 0 ? html`
          <table>
            <thead>
              <tr>
                <th>Name</th>
                <th>URL</th>
                <th><span class="visually-hidden">Actions</span></th>
              </tr>
            </thead>
            <tbody>
              ${this.webHooks.map(webHook => html`
                <tr>
                  <td class="primary">${webHook.description}</td>
                  <td class="secondary">${webHook.url}</td>
                  <td class="actions">
                    <button class="button-link" @click=${() => this.editWebHook(webHook)}>Edit</button>
                    <button class="button-link danger" @click=${() => this.deleteWebHook(webHook)}>Remove</button>
                  </td>
                </tr>
              `)}
            </tbody>
          </table>
        ` : html`
          <p class="empty">No webhooks yet.</p>
        `}

        <button id="add-web-hook" class="button-secondary" @click=${this.newWebHook}>+ Add a webhook</button>
      </section>

      <dialog @click=${this.closeOnBackdrop} @close=${this.onDialogClose}>
        <form class="dialog__body" @submit=${this.saveWebHook} novalidate>
          <h3>${editing ? 'Edit webhook' : 'Add a webhook'}</h3>

          ${this.errors.length > 0 ? html`
            <ul class="errors" role="alert">${this.errors.map(e => html`<li>${e}</li>`)}</ul>
          ` : ''}

          <div class="field">
            <label for="description">Name</label>
            <input id="description" name="description" required placeholder="e.g. Zapier"
              .value=${live(this.webHook?.description ?? '')}/>
            <p class="hint">Just for you, so you can tell your webhooks apart.</p>
          </div>
          <div class="field">
            <label for="url">URL</label>
            <input id="url" name="url" type="url" required placeholder="https://example.com/webhooks/forms"
              .value=${live(this.webHook?.url ?? '')}/>
            <p class="hint">We'll send a POST request with the submission as JSON to this address.</p>
          </div>

          <div class="dialog__actions">
            <button type="button" class="button-link" @click=${() => this.dialog.close()}>Cancel</button>
            <button id="save-web-hook" type="submit" class="button-primary" ?disabled=${this.saving}>
              ${this.saving ? 'Saving…' : 'Save'}
            </button>
          </div>
        </form>
      </dialog>
    `;
  }

  async openDialog(webHook: WebHook) {
    this.webHook = webHook;
    this.errors = [];
    this.saving = false;
    await this.updateComplete;
    this.dialog.showModal();
  }

  newWebHook() {
    this.openDialog({description: '', url: ''});
  }

  editWebHook(webHook: WebHook) {
    this.openDialog({...webHook});
  }

  saveWebHook(event: SubmitEvent) {
    event.preventDefault();
    const form = event.target as HTMLFormElement;
    const errors = [];
    const description = form.elements.namedItem('description') as HTMLInputElement;
    const url = form.elements.namedItem('url') as HTMLInputElement;
    if (description.validity.valueMissing) errors.push('Please give this webhook a name');
    if (url.validity.valueMissing) errors.push('Please enter a URL');
    else if (url.validity.typeMismatch) errors.push('Please enter a full URL, starting with https://');
    if (errors.length > 0) {
      this.errors = errors;
      return;
    }
    this.errors = [];
    this.saving = true;
    const formData = Object.fromEntries(new FormData(form));
    this.dispatchEvent(new CustomEvent('save-web-hook', {detail: {id: this.webHook.id, ...formData}}));
  }

  deleteWebHook(webHook: WebHook) {
    if (confirm(`Stop sending submissions to "${webHook.description}"?`)) {
      this.dispatchEvent(new CustomEvent('delete-web-hook', {detail: {id: webHook.id}}));
    }
  }

  closeOnBackdrop(event: MouseEvent) {
    if (event.target === this.dialog) {
      this.dialog.close();
    }
  }

  onDialogClose() {
    this.saving = false;
    this.errors = [];
  }
}
