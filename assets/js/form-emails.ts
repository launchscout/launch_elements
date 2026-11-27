import { html, LitElement } from 'lit'
import { customElement, property, query, state } from 'lit/decorators.js'
import { live } from 'lit/directives/live.js'
import adminStyles from '../css/admin.lit.scss';

type FormEmail = {
  id?: number;
  subject: string;
  email: string;
}

@customElement('form-emails')
export class FormEmailsElement extends LitElement {

  static styles = adminStyles;

  @property({type: Array, attribute: 'form-emails'})
  formEmails: Array<FormEmail> = [];

  @state()
  formEmail: FormEmail = null;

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
    window.addEventListener("phx:saved-form-email", this.onSaved);
    window.addEventListener("phx:form-email-error", this.onError);
  }

  disconnectedCallback() {
    window.removeEventListener("phx:saved-form-email", this.onSaved);
    window.removeEventListener("phx:form-email-error", this.onError);
    super.disconnectedCallback();
  }

  render() {
    const editing = this.formEmail?.id !== undefined;
    return html`
      <section class="panel">
        <div class="panel__header">
          <h3><span class="material-icons" aria-hidden="true">mail</span> Email notifications</h3>
          <p>Get an email every time someone submits this form.</p>
        </div>

        ${this.formEmails.length > 0 ? html`
          <table>
            <thead>
              <tr>
                <th>Send to</th>
                <th>Subject</th>
                <th><span class="visually-hidden">Actions</span></th>
              </tr>
            </thead>
            <tbody>
              ${this.formEmails.map(formEmail => html`
                <tr>
                  <td class="primary">${formEmail.email}</td>
                  <td class="secondary">${formEmail.subject || 'New form submission'}</td>
                  <td class="actions">
                    <button class="button-link" @click=${() => this.editFormEmail(formEmail)}>Edit</button>
                    <button class="button-link danger" @click=${() => this.deleteFormEmail(formEmail)}>Remove</button>
                  </td>
                </tr>
              `)}
            </tbody>
          </table>
        ` : html`
          <p class="empty">Nobody is getting emails yet.</p>
        `}

        <button id="add-form-email" class="button-secondary" @click=${this.newFormEmail}>+ Add an email address</button>
      </section>

      <dialog @click=${this.closeOnBackdrop} @close=${this.onDialogClose}>
        <form class="dialog__body" @submit=${this.saveFormEmail} novalidate>
          <h3>${editing ? 'Edit email notification' : 'Add an email notification'}</h3>

          ${this.errors.length > 0 ? html`
            <ul class="errors" role="alert">${this.errors.map(e => html`<li>${e}</li>`)}</ul>
          ` : ''}

          <div class="field">
            <label for="email">Send submissions to</label>
            <input id="email" name="email" type="email" required autocomplete="email"
              placeholder="you@example.com" .value=${live(this.formEmail?.email ?? '')}/>
          </div>
          <div class="field">
            <label for="subject">Subject line <span class="optional">(optional)</span></label>
            <input id="subject" name="subject" placeholder="New form submission"
              .value=${live(this.formEmail?.subject ?? '')}/>
            <p class="hint">Helps you spot these emails in your inbox.</p>
          </div>

          <div class="dialog__actions">
            <button type="button" class="button-link" @click=${() => this.dialog.close()}>Cancel</button>
            <button id="save-form-email" type="submit" class="button-primary" ?disabled=${this.saving}>
              ${this.saving ? 'Saving…' : 'Save'}
            </button>
          </div>
        </form>
      </dialog>
    `;
  }

  async openDialog(formEmail: FormEmail) {
    this.formEmail = formEmail;
    this.errors = [];
    this.saving = false;
    await this.updateComplete;
    this.dialog.showModal();
  }

  newFormEmail() {
    this.openDialog({subject: '', email: ''});
  }

  editFormEmail(formEmail: FormEmail) {
    this.openDialog({...formEmail});
  }

  saveFormEmail(event: SubmitEvent) {
    event.preventDefault();
    const form = event.target as HTMLFormElement;
    const email = form.elements.namedItem('email') as HTMLInputElement;
    if (email.validity.valueMissing) {
      this.errors = ['Please enter an email address'];
      return;
    }
    if (email.validity.typeMismatch) {
      this.errors = ['That doesn\'t look like a valid email address'];
      return;
    }
    this.errors = [];
    this.saving = true;
    const formData = Object.fromEntries(new FormData(form));
    this.dispatchEvent(new CustomEvent('save-form-email', {detail: {id: this.formEmail.id, ...formData}}));
  }

  deleteFormEmail(formEmail: FormEmail) {
    if (confirm(`Stop sending submissions to ${formEmail.email}?`)) {
      this.dispatchEvent(new CustomEvent('delete-form-email', {detail: {id: formEmail.id}}));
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
