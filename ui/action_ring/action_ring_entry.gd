class_name ActionRingEntry
extends RefCounted
## One verb on an action ring. An empty `refusal` means the verb is available; otherwise it shows
## disabled and the refusal is its reason.

var action: StringName
var label: String
var refusal: String


static func make(
	entry_action: StringName, entry_label: String, entry_refusal := ""
) -> ActionRingEntry:
	var entry := ActionRingEntry.new()
	entry.action = entry_action
	entry.label = entry_label
	entry.refusal = entry_refusal
	return entry
