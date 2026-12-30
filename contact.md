---
layout: default
title: "Contact Steve Polito"
cue: "Write a message"
search: true
excerpt: "Email me at stevepolito@hey.com"
---

<h2 class="introduction introduction--close">Want to get in touch?</h2>

Email me at <a href="mailto:stevepolito@hey.com">stevepolito@hey.com</a> or fill out the form below. You can also
find me on [GitHub][].

<form name="contact" data-netlify="true" method="POST" action="/thanks/" class="contact-form">
  <div class="contact-form__field">
    <label for="name" class="contact-form__label">Name</label>
    <input type="text" id="name" name="name" class="contact-form__input">
  </div>
  <div class="contact-form__field">
    <label for="email" class="contact-form__label">Email <span class="contact-form__hint">Required</span></label>
    <input type="email" id="email" name="email" class="contact-form__input" required>
  </div>
  <div class="contact-form__field contact-form__field--wide">
    <label for="message" class="contact-form__label">Message <span class="contact-form__hint">Required</span></label>
    <textarea id="message" name="message" class="contact-form__input contact-form__input--tall" required></textarea>
  </div>
  <button type="submit" class="button button--large">Send</button>
</form>

[github]: https://github.com/stevepolitodesign
