---
title: "Kitchen sink"
excerpt: "Every element that posts use, taken from real posts. Look at this page after changing styles. The tests check it for accessibility problems, and it's never published. This summary is over 160 characters long, so it's in the smaller size."
date: 2022-01-03
categories: ["Ruby on Rails", "Ruby"]
tags: ["Tutorial", "Web Development"]
resources:
  - title: "Source Code"
    url: "https://github.com/stevepolitodesign/rails-lazy-load-content-from-scratch"
  - title: "Lazy-loading content with Turbo Frames and skeleton loader"
    url: "https://boringrails.com/tips/turboframe-lazy-load-skeleton"
---

## Headings

The heading above is an h2, and every heading has a link to itself.

## Improving our interface with `composed_of`

### Load the issue in a new session

#### Allow pace to be set by a string

##### PaperTrail::Version.where(item_type: "Article", event: "destroy")

## Text

Additionally, I reviewed the artifact my [`/diff-explainer`][] skill generated, so that I could get
a sense of the **why** behind the change. This allows me to understand risks, trade-offs, and
alternative approaches. We _could_ have just updated the card to show the person's interest level.

We can confirm that hitting the <kbd>Return</kbd> key will still submit the form. Make sure you run
the `alt` text against the <del>htmlentities</del> [esc_attr][] function. I'm writing this on
February 17<sup>th</sup>, 2016.

## Lists

- Encrypt text files in open source projects so that they can be committed to your repository
  without exposing sensitive information.
- We create `PostSetupInstructionsJob` to print out the instructions for accessing our application.
  - Note that we have to call `Rails.application.routes.url_helpers` to gain access to the method.
  - You'll also note that we pass in a `host` and `port` as options.
- Taking secure personal notes.

1. Identify any preparatory refactors.
2. Implement the solution with a shameless green approach.

### Code inside a list

1. Caller sends filtered text

   ```ruby
   result = TopSecret::Text.filter("Ralph lives in Boston.")

   # Send this to the API
   result.output # => [PERSON_1] lives in [LOCATION_1].
   ```

2. Caller can "restore" from the mapping

   ```ruby
   response = "Hi [PERSON_1]! How is the weather in [LOCATION_1] today?"
   ```

   Then the text continues below the code.
   - The output is ready to use.

     ```ruby
     result.output # => Hi Ralph! How is the weather in Boston today?
     ```

3. Use ActiveRecord::Store to serialize data saved to the `meta_data` column.

   > We could create a separate column for each `accessor`, but using `ActiveRecord::Store` allows
   > for greater flexibility and keeps the database simple.

### Table and image inside a list

1. Configure the field using the following settings:

   | **Label** | **Machine Name** | **Field Type** | **Widget**    |
   | --------- | ---------------- | -------------- | ------------- |
   | Thumbnail | field_thumbnail  | Image          | Media browser |

2. Try on the shirt.

   ![Worcester Turtle Boy T-Shirt](/assets/images/turtle-boy-shirt.jpg)

3. Wear it to the fountain.

## Quotes and notes

> I have not run this project in a long time. Can you use /run to spin it up?

After a quote, the text goes on.

> Rack is the underlying technology behind nearly all of the web frameworks in the Ruby world.
>
> "Rack" is actually a few different things:
>
> - **An architecture** - Rack defines a very simple interface, and any code that conforms to this
>   interface can be used in a Rack application.
> - **A Ruby gem** - Rack is distributed as a Ruby gem that provides the glue code needed to compose
>   our code.

<aside role="note">
  <p>
    At the time of this writing, the View Transition API is <a href="https://developer.mozilla.org/en-US/docs/Web/API/View_Transition_API#browser_compatibility">supported</a>
    in all browsers except Firefox.
  </p>
</aside>

## Tables

| Join Codes in DB (before) | Chance Generated Join Code Exists |
| ------------------------- | --------------------------------- |
| 0                         | 0.0%                              |
| 1                         | 10.0%                             |
| 2                         | 20.0%                             |

| **Label**     | **Field Type** | **Widget**                | **Required** |
| ------------- | -------------- | ------------------------- | ------------ |
| Slide         | Image          | Image                     | Yes          |
| Caption       | Long Text      | Text area (multiple rows) | Yes          |
| Caption Color | Color Field    | Pre-selected color boxes  | Yes          |

## Code

```ruby
# /db/migrate/[timestamp]_create_runs.rb
class CreateRuns < ActiveRecord::Migration[7.0]
  def change
    create_table :runs do |t|
      t.interval :duration
      t.decimal :distance, null: false
      t.string :unit, null:  false

      t.timestamps
    end
  end
end
```

Lines that were added and removed:

```diff
 class Usage
   MAX_RPM = ENV.fetch("USAGE_MAX_RPM", 10).to_i
+  MAX_TPM = ENV.fetch("USAGE_MAX_TPM", 10_000).to_i

-  def track!
-    track_rpm!
+  def track!(total_tokens)
+    [ track_rpm!, track_tpm!(total_tokens) ]
   end
```

Highlighted lines:

<pre data-line="4,8-9">
<code class="language-javascript">// app/javascript/controllers/auto_save_controller.js
import { Controller } from "stimulus";

export default class extends Controller {
  static targets = ["form"];

  connect() {
    // Retrieve data from localStorage when the Controller loads.
    this.setFormData();
  }
}
</code>
</pre>

## Images and video

![Worcester Turtle Boy T-Shirt](/assets/images/turtle-boy-shirt.jpg)

{% youtube "https://www.youtube.com/watch?v=123" %}

## Buttons and forms

<p>
  <a class="button" href="#content">Red button</a>
  <a class="button button--gray" href="#content">Gray button</a>
</p>

<form class="contact-form">
  <div class="contact-form__field">
    <label for="name" class="contact-form__label">Name</label>
    <input type="text" id="name" class="contact-form__input">
  </div>
  <div class="contact-form__field">
    <label for="email" class="contact-form__label">Email <span class="contact-form__hint">Required</span></label>
    <input type="email" id="email" class="contact-form__input" required>
  </div>
  <div class="contact-form__field contact-form__field--wide">
    <label for="message" class="contact-form__label">Message <span class="contact-form__hint">Required</span></label>
    <textarea id="message" class="contact-form__input contact-form__input--tall" required></textarea>
  </div>
  <button type="button" class="button button--large">Send</button>
</form>

[`/diff-explainer`]: https://github.com/stevepolitodesign/skills#diff-explainer
[esc_attr]: https://developer.wordpress.org/reference/functions/esc_attr/
