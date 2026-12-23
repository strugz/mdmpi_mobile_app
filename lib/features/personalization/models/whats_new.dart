/// What's new, shown on Settings → About (Collection TODO item 15).
///
/// Kept in code, not in a file the phone would have to download: the About
/// screen must work offline. Newest first. When bumping the version, add a
/// group for it at the top (see `.claude/commands/bump-version.md`); the
/// screen shows the group for the running version, or the newest one when
/// the running version has no group yet.
library;

import 'package:flutter/widgets.dart';
import 'package:iconsax/iconsax.dart';

class WhatsNewGroup {
  const WhatsNewGroup({required this.version, required this.items});

  /// `major.minor.patch`, as in pubspec.
  final String version;
  final List<WhatsNewItem> items;

  /// The items for one department: its own area plus those for everyone.
  List<WhatsNewItem> itemsFor(String department) {
    final area = areaOf(department);
    return [
      for (final item in items)
        if (item.area == null || item.area!.toLowerCase() == area) item,
    ];
  }

  /// The notes area a department reads: Collection's own, and Logistics for
  /// everyone else, as Settings and the bottom navigation split them.
  static String areaOf(String department) =>
      department.trim().toLowerCase() == 'collection'
          ? 'collection'
          : 'logistics';
}

class WhatsNewItem {
  const WhatsNewItem({
    required this.title,
    required this.detail,
    this.area,
    this.icon = Iconsax.tick_circle,
  });

  /// A few words; the screen shows it bold.
  final String title;

  /// One or two short sentences.
  final String detail;

  /// "Collection", "Logistics", or null when it is for everyone. The screen
  /// groups by it, so it is said once per group, not on every line.
  final String? area;

  /// What the change is about, so the list can be scanned by eye.
  final IconData icon;
}

class BWhatsNew {
  BWhatsNew._();

  static const List<WhatsNewGroup> groups = [
    WhatsNewGroup(version: '1.1.129', items: [
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.shield_tick,
          title: 'Mistakes in a request can be corrected',
          detail: 'Entered something wrong? An admin can now fix the '
              'request, including its items, documents and photos. Tell '
              'them the request number and what it should be.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.edit_2,
          title: 'Admin panel, for admins only',
          detail: 'Admins open it in Settings → Admin panel. Every '
              'correction needs a reason and stays in the request\'s '
              'history.'),
    ]),
    WhatsNewGroup(version: '1.1.128', items: [
      WhatsNewItem(
          icon: Iconsax.info_circle,
          title: 'Small improvements',
          detail: 'Behind-the-scenes updates for the Collection team; '
              'nothing changes in how you work.'),
    ]),
    WhatsNewGroup(version: '1.1.127', items: [
      WhatsNewItem(
          icon: Iconsax.refresh,
          title: 'The app tells you when an update is out',
          detail: 'Once a day the app checks for a newer version and shows '
              'which build fits your phone. Update opens the download page.'),
      WhatsNewItem(
          icon: Iconsax.mobile,
          title: 'Check for updates in About',
          detail: 'Settings → About shows the build your phone gets, lets '
              'you change it, and has a Check for update button.'),
    ]),
    WhatsNewGroup(version: '1.1.126', items: [
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.shield_tick,
          title: 'Collections are saved safely',
          detail: 'A collection is saved together with its upload, so it '
              'can no longer go missing from Upload Data. "Saved" now '
              'shows only once it really is.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.refresh,
          title: 'Retry when a save fails',
          detail: 'If the phone cannot save a collection, you see "Not '
              'saved" with a Retry button, and the invoice stays unpaid '
              'until it is saved.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.edit,
          title: 'Cleaner scanned item names',
          detail: 'Scanned descriptions are corrected using items the app '
              'already knows, so "8ottle" reads as "Bottle".'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.box,
          title: 'Quantity, unit and batch in the right place',
          detail: 'A reading like "1.00 BOX" is split into quantity and '
              'unit, and a batch at the end of a description moves to '
              'Batches.'),
    ]),
    WhatsNewGroup(version: '1.1.125', items: [
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.camera,
          title: 'Proof photos are kept',
          detail: 'A proof photo is saved the moment you take it, so it is '
              'still there if you close the app before Drop Off. Retake '
              'removes the photo you just took.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.document_text,
          title: 'Better Goods Issue scans',
          detail: 'The scan now reads the client from the Comments, the GI '
              'No. and the Reference No.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.box,
          title: 'Batches on scanned items',
          detail: 'Batch and serial numbers are read as the item\'s batch. '
              'Tap an item to edit, add or remove its batches.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.crop,
          title: 'Crop the page before reading',
          detail: 'After you scan a document, you can crop and rotate the '
              'page before the app reads it.'),
    ]),
    WhatsNewGroup(version: '1.1.124', items: [
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.document_text,
          title: 'Add references to a scan',
          detail: 'When you check a scanned document, tap Add reference to '
              'type one in, or Scan references to read another page for '
              'its references only.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.edit_2,
          title: 'See and fix scanned items',
          detail: 'The scan now lists every item. Tap one to fix the code, '
              'quantity or unit, or remove it. Add item and Scan items add '
              'the ones the scan missed.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.clock,
          title: 'Departure time on Air / Sea / Land',
          detail: 'At Drop Off, enter the departure time with the waybill. '
              'It is saved on the request and sent in the Drop Off SMS.'),
    ]),
    WhatsNewGroup(version: '1.1.123', items: [
      WhatsNewItem(
          icon: Iconsax.simcard,
          title: 'See which SIM sends the SMS',
          detail: 'Settings → SMS SIM shows the SIM slot, network and number '
              'the app texts from. Tap it to allow phone access the first '
              'time.'),
      WhatsNewItem(
          icon: Iconsax.mobile,
          title: 'A build for Android 11 and below',
          detail: 'Phones on Android 11 or older get their own download so '
              'SMS sends work. The download link says which one to use.'),
      WhatsNewItem(
          icon: Iconsax.refresh,
          title: 'Updated app tools',
          detail: 'The app is built on newer Android tools. Nothing changes '
              'in how you use it.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.sms,
          title: 'SMS Outbox tells the truth',
          detail: 'An SMS the phone could not send (no load, no signal) no '
              'longer shows as Sent. It shows as not sent with the reason, '
              'and goes again by itself.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.receipt_item,
          title: 'Invoice list shows your tap',
          detail: 'Picking an invoice on an engagement now shows the tap, so '
              'you can see it registered.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.box_add,
          title: 'Faster Add Item from a photo',
          detail: 'Scanned Items → Capture or Attach File: the phone reads the '
              'item table itself first, so clear lists fill in quicker. Check '
              'the items before you save.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.calendar_edit,
          title: 'Back Load date check',
          detail: 'Submitting a Back Load with the delivery date unchanged now '
              'asks first: Change date or Submit anyway.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.user_minus,
          title: 'Helper can be left blank',
          detail: 'The Helper list has a None choice. In Re-assign Driver / '
              'Helper, picking None removes the helper from the request.'),
    ]),
    WhatsNewGroup(version: '1.1.119', items: [
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.box_add,
          title: 'Faster Add Item from a photo',
          detail: 'Scanned Items → Capture or Attach File: the phone reads the '
              'item table itself first, so clear lists fill in quicker. Check '
              'the items before you save.'),
    ]),
    WhatsNewGroup(version: '1.1.118', items: [
      WhatsNewItem(
          icon: Iconsax.book_1,
          title: 'Bible verses in modern English',
          detail: 'The Quote of the Day verses now use the World English '
              'Bible, so they are easier to read.'),
    ]),
    WhatsNewGroup(version: '1.1.117', items: [
      WhatsNewItem(
          icon: Iconsax.quote_up,
          title: 'Quote of the Day',
          detail: 'Each day, a healthy saying and a Bible verse pop up the '
              'first time you open the app. Tap Healthy tips for six simple '
              'tips, or open it anytime from Settings or the Login screen.'),
    ]),
    WhatsNewGroup(version: '1.1.116', items: [
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.brush_2,
          title: 'Pick your theme',
          detail: 'Settings → Theme: Ocean, Teal, Rose, Cocoa or Graphite, and '
              'Phone, Light or Dark. The whole app follows.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.brush_2,
          title: 'Pick your theme',
          detail: 'Settings → Theme: Ocean, Teal, Rose, Cocoa or Graphite, and '
              'Phone, Light or Dark. The header and buttons follow.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.scan,
          title: 'Scan a document to fill a request',
          detail: 'Home → Scan Document: take a photo of a Sales Invoice, DR or '
              'slip. The client, references and items fill in; check them '
              'before you save.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.user_search,
          title: 'The scan finds the client',
          detail: 'It matches the name on the document to your client list, '
              'asks you to pick when two are close, and remembers your pick.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.box_add,
          title: 'Items on Air / Sea / Land',
          detail: 'Add items to Air / Sea / Land requests as on Standard '
              'Delivery. View Items shows them and the SMS lists them.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.location,
          title: 'A delivery address per request',
          detail: 'Client has no saved address? Enter one for this Standard '
              'Delivery. The client\'s own record stays as it is.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.notification,
          title: 'A reminder of unfinished requests',
          detail: 'At 8 AM, and the first time you open the app each day, a '
              'notification counts your requests not yet delivered, taken out '
              'or received. Tap it to see them.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.task_square,
          title: 'Unfinished requests list',
          detail: 'Settings → Unfinished requests: every request still open, '
              'by type, oldest first. Tap one to open it. Turn the reminder '
              'off in Settings.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.info_circle,
          title: 'What\'s new after an update',
          detail: 'The first time you open a new version, its changes show '
              'over Home, one at a time. Settings → About keeps the list.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.message_text,
          title: 'A remark for each invoice',
          detail: 'Logging a step on two or more invoices? Give each its own '
              'remark, plus one for all.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.timer_1,
          title: 'Opening a case shows its progress',
          detail: 'The form says what it is saving while the case opens, and '
              'cannot be tapped twice.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.bus,
          title: 'Commute ID for commuting drivers',
          detail: 'No trip ticket? Turn on Commuting and the app fills in a '
              'Commute ID. No vehicle needed.'),
      WhatsNewItem(
          area: 'Logistics',
          icon: Iconsax.truck_fast,
          title: 'Stock Receive with its driver',
          detail: 'Enter the trip ticket, driver, helper and vehicle when you '
              'create the request; the driver sees it right away.'),
      WhatsNewItem(
          icon: Iconsax.info_circle,
          title: 'A clearer What\'s new',
          detail: 'This page: each change on its own card, grouped by area.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.chart_2,
          title: 'Actual Collection for your area',
          detail: 'With a default area set, Home shows your area\'s figure '
              'against its target. Switch to All areas for the team.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.receipt_2,
          title: 'Reconciliation invoices stay in the bucket',
          detail: 'Pick the exact invoices to claim. One collected in full is '
              'settled, and the case completes once all of them are.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.task_square,
          title: 'Easier invoice picking',
          detail: 'Select all on a reconciliation step, with the SI and P.O. '
              'number on every invoice.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.card,
          title: 'Pre-Collection card',
          detail: 'A new card on Home. Acquire an account from its page; '
              'Pre-Collection no longer settles the invoice.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.routing_2,
          title: 'Routing of Documents',
          detail: 'A new activity: pick the accounts, add your remarks.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.bank,
          title: 'Record Deposit',
          detail: 'Search for accounts. Remarks list one per line as '
              'Account - Amount; the check number is optional.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.user_add,
          title: 'Temporary accounts for advances',
          detail: 'Account not in the list? Record the advance under its name, '
              'then link it to the real account before applying.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.sms,
          title: 'SMS Outbox',
          detail: 'Texts send in the background and retry on their own. See '
              'the day\'s messages in Settings → SMS Outbox.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.printer,
          title: 'Calendar printout',
          detail: 'Print the month\'s calendar as a PDF for reimbursement.'),
      WhatsNewItem(
          area: 'Collection',
          icon: Iconsax.moon,
          title: 'Dark mode',
          detail: 'Tap the moon on Home to switch between light and dark.'),
    ]),
    WhatsNewGroup(version: '1.1.110', items: [
      WhatsNewItem(
          area: 'Collection',
          title: 'Team Activity for the Head',
          detail: 'A fifth tab for the Head of Collection: a calendar of what '
              'every collector has uploaded, for the whole team or one person.'),
      WhatsNewItem(
          area: 'Collection',
          title: 'My Head',
          detail: 'Settings → My Head: choose who receives your Done '
              'Engagement notices. It follows you to another phone.'),
      WhatsNewItem(
          area: 'Collection',
          title: 'Engagement History filters',
          detail: 'Today by default, with a From–To date range and a status '
              'filter that names every status, Advance Payment included.'),
      WhatsNewItem(
          area: 'Collection',
          title: 'Actual Collection is the team\'s figure',
          detail: 'Posted by the office on the web, with the team target. '
              'Deposits are your activity only and count toward neither.'),
      WhatsNewItem(
          area: 'Collection',
          title: 'Record Deposit is bank, amount and check number',
          detail: 'No account or invoices to pick. It is saved as your activity.'),
      WhatsNewItem(
          area: 'Collection',
          title: 'Apply advance with a P.O. number',
          detail: 'The P.O. rides along when the advance creates the invoice.'),
      WhatsNewItem(
          area: 'Collection',
          title: 'Amounts format as you type',
          detail: 'Thousands separators appear while typing; two decimals are '
              'padded when you leave the field.'),
      WhatsNewItem(
          area: 'Collection',
          title: 'Upload outbox shows why',
          detail: 'A rejected upload now shows the server\'s reason under the '
              'attempt count.'),
      WhatsNewItem(
          area: 'Collection',
          title: 'Settings: default area, storage, about',
          detail: 'Open the bucket on your territory, see what is on the '
              'phone, and read this list.'),
    ]),
  ];

  /// The group for [version], else the newest.
  static WhatsNewGroup? forVersion(String version) {
    if (groups.isEmpty) return null;
    final v = version.trim();
    for (final g in groups) {
      if (g.version == v) return g;
    }
    return groups.first;
  }

  /// The group filed under exactly [version], or null. The post-login prompt
  /// uses this rather than [forVersion]: a build with no notes of its own
  /// must not make everyone walk through an older list again.
  static WhatsNewGroup? exactly(String version) {
    final v = version.trim();
    for (final g in groups) {
      if (g.version == v) return g;
    }
    return null;
  }
}
