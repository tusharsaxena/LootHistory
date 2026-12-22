# Candidates: LibKa0s v1.139.0 -> v1.139.1

**Class A (delivered on the copy):** WidgetsSearchBox 2. The box sets its insets only when they move and
treats a same-text re-fire as no change, so the client's `OnTextChanged` from `SetTextInsets` no longer
loops once a frame. For Loot History: the browser's Search box stops re-firing once a frame on Forever, so its 0.15 s typing debounce settles and the caret blinks.

**Class B / C:** none. The release adds no member and no module.
