/// The public website share links point to (Task 6.2). Set per build with --dart-define=PUBLIC_WEB_URL=...
const publicWebUrl = String.fromEnvironment('PUBLIC_WEB_URL', defaultValue: 'https://procap.brickbytes.in');

/// The person's public profile, which is also their invite link.
String profileLink(String shareCode) => '$publicWebUrl/u/$shareCode';

/// A certificate's check page (Task 6.3), still carrying the holder's invite code.
String certificateLink(String certificateId, String shareCode) => '$publicWebUrl/c/$certificateId?ref=$shareCode';
