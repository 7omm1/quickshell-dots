# Commits

Use Conventional Commits: format commit subjects as `type: description` or `type(scope): description`, using types such as `feat`, `fix`, `docs`, `refactor`, `test`, and `chore` as appropriate.

# Code comments

Write code comments in English. Include comments when they provide useful context about the code, and avoid comments that merely explain obvious details or refer to the user's requests.

# Panel backgrounds

- Give all panels translucent backgrounds with blur. Apply the Hyprland layer blur rule to the surface that actually draws the background, including the shared screen frame for panels integrated into it. Preserve continuous shapes and avoid blur halos or seams at panel edges.

# Bar popout panels

- For new panels that open below the bar like notifications, battery, Wi-Fi, or volume, use the shared `Page` and frame in `bar/BarPopout.qml`. Register the page in `sizePage` and connect it to the existing `UIState.barPanel` selection; keep panel-specific content in its own component.
- Do not display development comments, implementation details, or explanatory text inside panels. Include only text that helps users understand or operate the panel.
- Preserve the shared panel geometry, padding, color, concave top corners, rounded bottom corners, and the opening, closing, resizing, and panel-switch animations. Reuse `sidebar/DropReveal.qml` through the shared frame rather than creating separate animations or copying fixed values into the panel.
- Keep the popout background and its corners in one continuous shape. Drawing translucent corners and the panel body as separate overlapping or adjacent shapes can produce visible seams or dark vertical lines.
- When changing the shared frame or adding a bar popout, visually check both top corners and the panel edges against light and dark backgrounds, at available display scales, during opening, closing, and transitions between panels. Check that content fits and that hover and Escape behavior still work. If a visual check is unavailable, say so.

# Panels attached to screen edges

- Make panels emerge from the existing screen frame or bar, with outward concave corners joined to that edge. Keep the background and corners in one continuous shape to avoid seams, and add a soft shadow that follows the panel shape.
- When a panel or app surface meets the screen frame, incorporate its animated geometry into the frame’s continuous background and shadow, as in `bar/AlertEdgePanel.qml` and `bar/ScreenFrame.qml`. Do not overlay a separate translucent panel or shadow on the frame: overlapping surfaces can darken the edge and reveal seams. Extend the unified shape to every screen edge it touches, including both edges at a corner, and preserve the union throughout opening, closing, and resizing.
- Use the existing `sidebar/DropReveal.qml` animation for smooth, interruptible opening and closing. Preserve smooth resizing and transitions, and keep the current content visible throughout the closing animation before clearing its state.
- For hover-activated panels, make the activation area reach the actual screen edge and keep it stable while the panel is open. Moving between the activation area and the panel must not cause flicker, repeated opening, or accidental closing. Close smoothly after the pointer leaves both areas, allowing a short grace period.
- For bottom-edge hover panels, align the activation area with the full width of the open panel, as in `launcher/BottomLauncherTrigger.qml`, and keep it stable during opening, closing, and resizing.
- Do not close a search panel while it contains a query merely because its results shrink and leave the pointer outside. Support keyboard focus and typing as soon as the panel opens, including when the pointer remains at the screen edge; Escape must close it, and outside clicks must behave consistently with the panel's interaction model. Panels opened by a keyboard shortcut must remain open when the pointer is elsewhere.
- Check the panel's attachment, corners, shadow, and edges on light and dark backgrounds and at available display scales. Test opening, closing, resizing, pointer transitions, outside clicks, keyboard focus, and Escape. If a visual or interactive check is unavailable, say so.
