# Using Life 0.6.1 R5

[Read the overview](../README.md) / [Browse the English gallery](../Gallery.md)

## Five places to start

| Area | A useful first action |
| --- | --- |
| Master | Say what happened, review the suggestion and tap the checkmark. A saved entry has its own controls. |
| Portal | Open a tool such as Ledger or Metrics. Use the sliders to manage the order and pinned queries. |
| Feed | Browse activity from life tracks and revisit older entries. Adjust recommendations in Me. |
| Atlas | Check a day in Calendar or open a result from Master. Long-press the Atlas tab for the data catalog. |
| Me | Manage life tracks, rules, Knowledge and preferences for the current space. |

## Try a complete interaction

1. Open Master in the English interface. For the walkthrough, leave the model off and enable **Auto-save from chat**.
2. Send “My blood glucose was 104 mg/dL at 8 pm today, after dinner.”
3. While the review is open, send “Actually, it was 106 mg/dL.” Check the value, unit and time, then tap the checkmark.
4. Open **Portal → Metrics → Glucose** to see the saved point. The shape of the chart depends on your previous readings.
5. Return to Master and ask “What was my average glucose over the last 7 days?” Confirm the search. Tap the result count to inspect individual values in Atlas.

The example includes six earlier readings. Its seven values are 111, 106, 114, 109, 103, 108 and 106 mg/dL. Together they average 108.14 mg/dL. The initial 104 was corrected before confirmation.

Atlas uses the records and links available in the current space. Local parsing supports specific questions and follow-ups. Check how the app interpreted your filters, particularly when an outing contains several purchases or when people share names. Uncertain links may need review.

## Build a project tool

Open **Portal → Current projects → Build**. Start from a template and borrow blocks from another tool. The builder offers 17 starting options, including Blank, and 11 field types. In the [film example](../Showcase/Overview/04-Build-a-Tracker.png), the rating and stage describe a roll, a text field holds the location, and a counter tracks frames. Use Preview to try the controls. Save the project to open its list, calendar or table.

## Storage and optional services

Sample and personal spaces have separate records. The Mac preview uses `~/Library/Application Support/LifeLab061`. Back up this directory with Life closed before changing versions. Mac 0.6.1 builds use the same files. Opening an older build and saving changes can discard newer fields. There is no automatic sync with iPhone.

- **DeepSeek** is optional. In **Me → Preferences → Master**, open DeepSeek and enter your own key. The connection test sends one short request to each of Flash and Pro. Successful setup stores the key in the system Keychain for this space. Requests can incur charges. Conversations and some Atlas questions may leave the device. Local filtering can miss sensitive information. Disable cloud chat before entering private details.
- **Knowledge** groups recent interests on the device. Review the source items by expanding a topic. Repeated custom tags start locked. Only subscribe to a term you are comfortable sending to a search provider.
- **Online search** starts off. Crossref looks up publication metadata. Tavily needs a separate key for web search. A search uses one public topic term. The service sees that term and connection information. Automatic refresh requires a separate choice. While the app is active, it attempts at most one eligible topic per space per 24 hours, with a seven-day interval for the same topic and source. Sharing relevant public excerpts with DeepSeek has its own switch.
- **Erase** is in Me. Select the scope, type the requested confirmation and review the final prompt. This removes local records, settings, attachments and saved keys in the selected spaces. Copies on other devices, exports, backups and information already sent to service providers remain separate.

## Rebuild the gallery

With Xcode and Python 3 available on the Mac, run the following from the project root.

```sh
sh Scripts/Showcase/render.sh
```

The script builds a temporary capture target, renders the app with fictional in-memory records and exports English PNGs and an offline HTML index to a new temporary folder. It prints the destination. Some screens use prepared states to show a particular moment. No live model or search provider supplies the example conversations. Dates, window rendering and text layout can vary by computer. Review the output before replacing the checked-in gallery.

## Release checks

The release was checked on Mac with 71 regression groups, an ad hoc signed Apple silicon build, and an unsigned generic iOS build. The iOS build checks compilation. Physical-device gestures, haptics, notifications and background behavior still need device testing. Cloud responses in the regression suite are simulated.

## Design notes in Chinese

- [Master and its action rules](Master-Skills.zh.md)
- [Knowledge and privacy controls](Knowledge.zh.md)
- [Earlier R2 design specification](Design-R2.zh.md)
- [Archived R4 Pro evaluation](Pro-Evaluation.md) and [sample conversations](Pro-Examples.md)
