---
layout: default
title: "Contact Steve Polito"
excerpt: "Email me at stevepolito@hey.com"
---

Want to get in touch? Email me at <a href="mailto:stevepolito@hey.com">stevepolito@hey.com</a> or fill out the form
below.

You can also find me on [Twitter][] and [GitHub][].

<form name="contact" data-netlify="true" method="POST" action="/thanks/" class="contact-form stack">
  <div class="contact-form__row">
    <div class="contact-form__field contact-form__field--narrow">
      <label for="name" class="contact-form__label">Name</label>
      <input type="text" id="name" name="name" class="contact-form__input">
    </div>
    <div class="contact-form__field contact-form__field--narrow">
      <label for="email" class="contact-form__label">Email</label>
      <input type="email" id="email" name="email" class="contact-form__input" required>
      <div class="contact-form__hint">Required</div>
    </div>
  </div>
  <div class="contact-form__row">
    <div class="contact-form__field">
      <label for="message" class="contact-form__label">Message</label>
      <textarea id="message" name="message" class="contact-form__input" required></textarea>
      <div class="contact-form__hint">Required</div>
    </div>
  </div>
  <div class="contact-form__row">
    <div class="contact-form__field contact-form__field--narrow">
      <button type="submit" class="button button--primary">Send</button>
    </div>
  </div>
</form>

[twitter]: https://twitter.com/stevepolitodsgn
[github]: https://github.com/stevepolitodesign
