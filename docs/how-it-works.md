# How backSweep works

[Leer en castellano](how-it-works.es.md)

backSweep does not clean anything by itself. It runs the `mo` command, reads what the command prints and draws it. What gets deleted is always decided by Mole.

## The menu and the bubble

The menu is a `MenuBarExtra` in window style, the control that macOS offers for this kind of app. macOS closes that window as soon as another one takes the focus. That is right for a menu, but not for a cleanup that waits for a password.

For this reason the previews and the commands open in a second window with the shape of a bubble, whose arrow points to the icon. The bubble of a finished preview closes with a click outside. While the preview is running it stays, because macOS may ask for a permission at that moment. The bubble of a cleanup stays until the user exits. If the menu is opened in the meantime, the bubble is put away, the command goes on, and the same menu entry shows it again. If the command ends in the meantime, the menu says how it ended and the result is kept until it is seen, or until a newer preview is used to run the same command again.

## Safety

* The part of the code that works in the background only accepts previews, and it always adds `--dry-run`. A real cleanup cannot be started from there.
* A real command opens in the bubble with a confirmation. Until **Clean now** or **Optimize now** is pressed, no process is started. The second click of a double click is ignored, so it cannot confirm by accident.
* A preview never asks for the password. Mole then leaves the system caches out of the total, and the app says so.
* While a command is running, quitting backSweep asks for confirmation, because it would stop the command halfway.
* **Stop** is Control-C for the whole of Mole. Some steps of Mole take the terminal for themselves, and there the key alone would stop the step and Mole would go on with the next one.
* backSweep tells Mole which of its two ways of limiting the time of a step to use. With the other one, which needs `timeout` of coreutils, a deletion could go on for some seconds after stopping, cancelling or quitting.

## The password

The command runs in a terminal inside the bubble (a pseudoterminal of macOS, drawn by the app). The password is asked for by `sudo`, not by backSweep. Each key goes to that terminal as it is pressed. The app does not gather the password, show it or write it anywhere.

## The figures

The total is the one Mole prints. A `+` after it means that there is more: Mole adds one when it could not measure everything, and backSweep also does when another tool deletes part of it, such as `npm cache · would clean`, because Mole leaves that out of its total, or when Mole skips an app that is in use. The preview then names it, because a cleanup deletes its caches if it is closed by then.

The parts of the chart come from the detailed list that Mole leaves in `~/.config/mole/clean-list.txt`, because some of the lines on screen have no size. While the preview is still running, that list does not exist yet and the parts are added up from the lines on screen, so they can change at the end.

The free space in the menu is the one macOS gives for important uses. It can be higher than the one in Disk Utility, because it includes what macOS can delete when it needs room.
