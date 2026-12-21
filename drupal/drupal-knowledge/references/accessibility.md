# Accessibility

Drupal-specific rules for admin forms, render arrays, and Drupal JavaScript and AJAX. Target WCAG 2.2 AA unless the project states another target. Whether a change needs an accessibility test is decided by the `testing-standards` skill.

## Form API

- Use native elements and the labelling Form API already renders before reaching for ARIA. Core outputs `<label for>`, a fieldset legend for grouped controls, and `aria-describedby` pointing at `#description`. Hand-written ARIA on top usually duplicates or contradicts it.
- Give every input a meaningful `#title`. If the title is visually redundant, keep it and set `#title_display => 'invisible'`, so screen readers still get a label.
- Put instructions in `#description`, not in the title or a placeholder.
- `radios` and `checkboxes` already render inside a fieldset with the `#title` as legend when they have a `#title` or `#description` (`CompositeFormElementTrait::preRenderCompositeFormElement()`). Do not wrap them in another fieldset.

## Hiding content

- `.visually-hidden` hides content on screen but keeps it for screen readers. Add `.focusable` when it must appear on keyboard focus, as with skip links.
- The `hidden` attribute, the `.hidden` class, and `display: none` hide content from screen readers too.
- `#states` shows and hides elements in the browser by toggling `display`, so a hidden element is hidden from screen readers as well. It is not access control: the element is still in the HTML and still processed on submit. Use `#access` for anything a user must not see or change.

## JavaScript and AJAX

- Announce updates a screen reader would otherwise miss, such as filtered results or a finished save, with `Drupal.announce()`, and add `core/drupal.announce` to the library's dependencies.
- From an AJAX callback, return an `AnnounceCommand` instead; it attaches `core/drupal.announce` itself. `MessageCommand` already announces its message, so do not pair it with an `AnnounceCommand` carrying the same text.
- If an AJAX response replaces the element that had focus, move focus somewhere meaningful. `FocusFirstCommand($selector)` focuses the first tabbable element inside a container, or the container itself if it is focusable. `InvokeCommand($selector, 'focus')` focuses one specific element. Core has no `FocusCommand`.
- To act on content an AJAX response inserted, use a `Drupal.behaviors` `attach` function, which core runs on the new content. The document event core triggers after a Drupal AJAX request is jQuery's `ajaxSuccess`; there is no `drupalAjaxSuccess` event.

## Controls and images

- Give icon-only buttons and links an accessible name, with visually hidden text or `aria-label`. The decorative icon inside can carry `aria-hidden="true"`.
- Keep a visible keyboard focus indicator. Do not remove outlines without a replacement.
- Pass a meaningful `#alt` for images that carry information. The core `image` theme hook defaults `alt` to an empty string, which marks the image as decorative.
