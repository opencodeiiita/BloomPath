Issue: #24

Created all the UI in Material 3 (light & dark) based on 390px width. If you look in the repo you'll find all the design work under `design/CodeWithVaradCodes/` and you should be able to do a quick pass through the designs from those assets.

**Live mirror (Framer, same frames as editable layers):** https://framer.com/projects/FTgCpBm7PjZFI4lXPAch

# What I built

There are 12 screens in all (as per the issue); Splash screen, 3-screen Onboarding wizard, Login/Signup, Today/Home, Explore (with NL goal entry), AI Breathing loader, Roadmap preview & timeline, My Pathways (Active/Paused/Completed), Task Detail (with Adapt task before/after), Progress screen (chart, heatmap & badges), Reminders, and Profile & Settings (with disclaimer). Each is exported as two images, dark and light, at 390 x 844.

On the Today/Home screen I created three variations (if you load the prototype you'll see that pressing 1/2/3 cycles through them) - a subdued minimal one, a large type editorial style, and a more 'played' filled card style. I opted for the subdued version as this is a screen that BloomPath will be opened to each day to complete a number of tasks, and I felt a calm and immediate style was more suitable than an 'exciting' one. I have retained some 'fun' on the Breathing loader screen.

There is also a components view showing TaskCard in its three states (pending/completed/skipped), category chips, streak pill, quota badge, error and offline banners, buttons, segmented control, switches, bottom nav and two empty states (no tasks for today, all reminders switched off). The text used in the screens is from the Circadian Sleep Reset template, found under `content/templates/` so the designs look like genuine app screenshots and not placeholder text.

# Tokens

The `tokens.md` file contains the complete set of tokens: the M3 colour system based on our current brand colours (`design/thenix09/brand.md`); emerald (#0F4C3A), teal (#14B8A6), cream and slate, Inter. Plus a type scale, 4dp spacing, corner radii and motion parameters, each mapped to the corresponding `ColorScheme.fromSeed...` in the app.

Whilst checking contrasts (i.e. Calculating the ratios) I noticed that the brand teal colour has a ratio of 2.49:1 against white. I have therefore used the emerald (deep) colour for text and button fills (9.93:1), leaving the teal for graphical purposes. The contrast ratios for the various colour combinations are included in `tokens.md`.

# Files in this PR

- `prototype/index.html` is the prototype; just open the file in a browser, no build required, you can click through all the tasks, tabs, switches etc. and trigger the "Adapt task" modal.
- `tokens.md` - design tokens
- `exports/` - PNGs of each frame (24 screens and components, in both themes, plus the 3 variants of the Home screen)

# Things I checked

- I've checked all the screens at 390px wide (Light & Dark) and stepped through the exported frames in turn - spotted a couple of instances where content was being clipped at the bottom (Explore's safety message, disclaimer on the profile, badges on the progress screen) and will correct these before I submit.
- I've calculated the contrast ratios for the key text/background colour combinations and they're all AA or above for body text.
- The safety/disclaimer information is displayed in the relevant screens (i.e. Explore, Roadmap and Profile) and there is also a notice when the device is offline (the app allows for this).

Thanks!
