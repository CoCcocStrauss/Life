# Life

A personal workspace for iPhone, with a native Mac preview. Write a message, confirm what it means and open the record it creates.

**0.6.1 R5** &nbsp; / &nbsp; SwiftUI &nbsp; / &nbsp; English and Simplified Chinese

[Full gallery](Gallery.md) &nbsp; / &nbsp; [User guide](Docs/Guide.md) &nbsp; / &nbsp; [Build and run](#build-and-run)

## Master

“I checked after dinner. Actually, it was 106.”

Master keeps the time and meal context when you correct the value. Tap the checkmark to save one reading. Its preview replaces the question, and the chart updates in Metrics.

[![Master reviews a glucose reading, corrects 104 to 106 mg/dL and saves it to the week’s chart](Showcase/Overview/01-Master-Glucose.png)](Showcase/Overview/01-Master-Glucose.png)

[Follow the seven-day average back to its records](Showcase/Overview/09-Weekly-Average.png) &nbsp; / &nbsp; [Compare three kinds of chat receipts](Showcase/Overview/10-Master-Receipts.png)

## Holology

What ties a photography collection to two bookbinding tutorials and a wish to make a book by hand? Open an interest to see which entries contributed to it, then ask Master for the sources. **Holology** is the name of this walkthrough. Find it in the app under **Me → Knowledge**.

[![Interest counts, sources for Bookbinding and the corresponding conversation](Showcase/Overview/02-Holology.png)](Showcase/Overview/02-Holology.png)

## Manage Tools

Pin the query you use every morning. Move a section up. Give a short project its own tool. The film tracker combines a rating, a production stage, a location and a frame counter.

[![Portal, Manage Tools, project controls and the finished film tracker](Showcase/Overview/03-Manage-Tools.png)](Showcase/Overview/03-Manage-Tools.png)

[Build the film tracker](Showcase/Overview/04-Build-a-Tracker.png) &nbsp; / &nbsp; [See a purchase update inventory](Showcase/Overview/06-Supplies.png)

## Atlas

“Who did I meet most in the last six months?” Then, “How much did I spend with her?” Master carries the person and date range into the next question. Open the result to check the payments that make up the total.

[![A conversation about Mia opens six linked expenses in Atlas](Showcase/Overview/05-Atlas-Outings.png)](Showcase/Overview/05-Atlas-Outings.png)

The [gallery](Gallery.md) contains **10 walkthroughs and 45 individual screens**. The screenshots use fictional conversations and records rendered in the native Mac preview. They demonstrate the interface, including staged states. They are independent of any live model evaluation.

## Build and run

### iPhone

Open `Life.xcodeproj` in Xcode with the iOS SDK installed. Select the **Life** scheme and an iOS 17 or newer simulator. For your own iPhone, select a signing team and a bundle identifier you control in **Signing & Capabilities**. Keep the same identifier and team when updating an existing installation.

### Mac preview

Use an Apple silicon Mac running macOS 15 or newer with Xcode selected. From the project root, run

```sh
sh Scripts/test.sh --build
open ../Life-Lab.app
```

Quit other 0.6.1 builds first. They share the same Mac data folder. The Mac preview and the iPhone app keep separate local data.

### Tests

```sh
sh Scripts/test.sh
```

The regression suite runs in temporary storage and simulates the cloud services. To render the English gallery from sample records, see the [capture instructions](Docs/Guide.md#rebuild-the-gallery).

## Your data

Life works locally without a login, a model download or a server of your own. Each space has separate controls for optional DeepSeek conversations and public-topic searches. Enabling a provider can send data to that provider and may incur charges. Keep private conversations offline. Read the [data guide](Docs/Guide.md#storage-and-optional-services) before enabling connections.

R5 is a personal development build. The health tools record observations and display history. They do not provide clinical guidance.
