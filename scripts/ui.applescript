-- Small remote control for the interface test.
-- open | press <title> | has <text> | type <text> | dump
on run arguments
	set operation to item 1 of arguments
	tell application "System Events" to tell process "backSweep"
		if operation is "open" then
			click menu bar item 1 of menu bar (count of menu bars)
			return "ok"
		else if operation is "type" then
			keystroke (item 2 of arguments)
			key code 36
			return "ok"
		end if
	end tell
	set found to my elements()
	if operation is "dump" then
		set report to ""
		repeat with entry in found
			set report to report & (|role| of entry) & " | " & (|text| of entry) & linefeed
		end repeat
		return report
	end if
	set wanted to item 2 of arguments
	if operation is "has" then
		repeat with entry in found
			if (|text| of entry) contains wanted then return true
		end repeat
		return false
	else if operation is "press" then
		-- "Clean" must not press "Cleanup preview", and a row can end with its status.
		repeat with entry in found
			set label to |text| of entry
			if (|role| of entry) is "AXButton" and (label is wanted or label starts with (wanted & ",")) then
				tell application "System Events" to click (|element| of entry)
				return "ok"
			end if
		end repeat
		error "There is no button named " & wanted
	end if
end run

on elements()
	set found to {}
	tell application "System Events" to tell process "backSweep"
		repeat with w in windows
			set everything to entire contents of w
			repeat with i from 1 to count of everything
				set e to item i of everything
				set t to ""
				try
					repeat with v in {name of e, description of e, value of e}
						if contents of v is not missing value then set t to t & " " & (contents of v as text)
					end repeat
				end try
				if t is not "" then set t to text 2 thru -1 of t
				set end of found to {|element|:e, |role|:role of e, |text|:t}
			end repeat
		end repeat
	end tell
	return found
end elements
