// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'ProCap';

  @override
  String get tabHome => 'Home';

  @override
  String get tabLearn => 'Learn';

  @override
  String get tabPlay => 'Play';

  @override
  String get tabChat => 'Chat';

  @override
  String get tabProfile => 'Profile';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'Phone setting';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get loginTitle => 'Enter your mobile number';

  @override
  String get loginSubtitle => 'We will send a 6-digit code by SMS.';

  @override
  String get phoneLabel => 'Mobile number';

  @override
  String get getCode => 'Get code';

  @override
  String get codeTitle => 'Enter the code';

  @override
  String codeSentTo(String phone) {
    return 'Sent by SMS to $phone';
  }

  @override
  String get codeLabel => '6-digit code';

  @override
  String get continueButton => 'Continue';

  @override
  String get changeNumber => 'Change number';

  @override
  String get resendCode => 'Send the code again';

  @override
  String resendIn(int seconds) {
    return 'Send again in $seconds seconds';
  }

  @override
  String get codeSentAgain => 'New code sent';

  @override
  String get errorWrongCode =>
      'That code is not right. Check the SMS and try again.';

  @override
  String get errorTooManyTries =>
      'Too many tries. Please wait a few minutes and try again.';

  @override
  String get errorAccountClosed =>
      'This account was closed because it broke the ProCap rules three times.';

  @override
  String get errorNoInternet =>
      'No internet. Check your connection and try again.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get signOut => 'Sign out';

  @override
  String get starting => 'Getting your profile ready';

  @override
  String get profileUnavailable => 'We could not load your profile.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get onboardingTitle => 'Tell us about you';

  @override
  String get onboardingSubtitle =>
      'Other associates and companies will see this.';

  @override
  String get addPhoto => 'Add photo';

  @override
  String get changePhoto => 'Change photo';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get choosePhoto => 'Choose from gallery';

  @override
  String get fullNameLabel => 'Your name';

  @override
  String get cityLabel => 'Your city';

  @override
  String get companyLabel => 'Company you work with (optional)';

  @override
  String get confirmAdult => 'I am 18 years or older';

  @override
  String get photoNotSupported =>
      'This photo type is not supported. Please choose another photo.';

  @override
  String get cityJaipur => 'Jaipur';

  @override
  String get cityJodhpur => 'Jodhpur';

  @override
  String get cityUdaipur => 'Udaipur';

  @override
  String get cityKota => 'Kota';

  @override
  String get cityAjmer => 'Ajmer';

  @override
  String get cityBhiwadi => 'Bhiwadi';

  @override
  String get cityOther => 'Another city';

  @override
  String get privacyTitle => 'Your privacy';

  @override
  String get privacyIntro =>
      'You decide how ProCap uses your information. You can change this any time in Profile.';

  @override
  String get consentCoreTitle =>
      'I agree to ProCap keeping my profile and activity to run the app';

  @override
  String get consentCoreDetail =>
      'Needed to use ProCap: your profile, teams, points and rank. Your phone number is only for signing in and is never shown to anyone unless you choose.';

  @override
  String get privacyChoicesHeading => 'You choose';

  @override
  String get consentPersonalisedFeedTitle => 'Show me posts I will like';

  @override
  String get consentPersonalisedFeedDetail =>
      'Uses what you watch, like and search. If off, you see the newest posts.';

  @override
  String get consentAdTargetingTitle => 'Show ads that match my interests';

  @override
  String get consentAdTargetingDetail =>
      'Uses your interests, city and rank. If off, you still see ads, but not chosen for you.';

  @override
  String get consentLocationTitle => 'Show my area to my connections';

  @override
  String get consentLocationDetail =>
      'Only your area, never your exact place, and only when you open the app.';

  @override
  String get consentChatAnalysisTitle => 'Let ProCap understand chat topics';

  @override
  String get consentChatAnalysisDetail =>
      'A computer looks for topics. No person reads your chats, and companies never see them.';

  @override
  String get consentRecruiterVisibilityTitle =>
      'Let companies find me for work';

  @override
  String get consentRecruiterVisibilityDetail =>
      'Companies see your profile, rank and certificates, never your phone number.';

  @override
  String get privacyChoices => 'Privacy choices';

  @override
  String get privacyCoreNote =>
      'To stop ProCap keeping your profile, delete your account.';

  @override
  String get choiceNotSaved => 'Your choice was not saved. Please try again.';

  @override
  String get editProfile => 'Edit profile';

  @override
  String get save => 'Save';

  @override
  String get settingsHeading => 'Settings';

  @override
  String get skillsLabel => 'Skills';

  @override
  String get addSkillLabel => 'Add a skill';

  @override
  String get addSkill => 'Add';

  @override
  String removeSkill(String skill) {
    return 'Remove $skill';
  }

  @override
  String get skillsLimit => 'You can add up to 10 skills.';

  @override
  String get educationLabel => 'Education (optional)';

  @override
  String get experienceLabel => 'Years in real estate (optional)';

  @override
  String experienceYears(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years years in real estate',
      one: '1 year in real estate',
      zero: 'New to real estate',
    );
    return '$_temp0';
  }

  @override
  String educationValue(String education) {
    return 'Studied: $education';
  }

  @override
  String get profileSaved => 'Profile saved';

  @override
  String get profileNotFound => 'This profile is not available.';

  @override
  String get deviceInUseTitle => 'This phone already has a ProCap account';

  @override
  String get deviceInUseBody =>
      'Each phone can have only one ProCap account. Sign in with the number first used on this phone, or use another phone.';

  @override
  String get getVerified => 'Get verified';

  @override
  String get verifyIntro =>
      'Add your RERA registration so companies and associates can trust your profile. The verified tick appears once our team has checked it.';

  @override
  String get reraNumberLabel => 'RERA registration number';

  @override
  String get reraNumberHint => 'For example RAJ/A/2019/1234';

  @override
  String get certificatePhoto => 'Photo of your RERA certificate';

  @override
  String get addCertificatePhoto => 'Add certificate photo';

  @override
  String get sendForReview => 'Send for review';

  @override
  String get verificationNone =>
      'Add your RERA number to get the verified tick';

  @override
  String get verificationPending =>
      'Waiting for review. We check within 2 working days.';

  @override
  String get verificationApproved => 'Verified';

  @override
  String get reraVerified => 'RERA verified';

  @override
  String verificationRejected(String reason) {
    return 'Not approved: $reason';
  }

  @override
  String get verificationTryAgain => 'Fix it and send again.';

  @override
  String get verificationSent => 'Sent for review';

  @override
  String get loading => 'Loading';

  @override
  String get writePost => 'Write a post';

  @override
  String get newPostHint => 'What do you want to share?';

  @override
  String get postButton => 'Post';

  @override
  String get posted => 'Posted';

  @override
  String get feedEmpty => 'No posts yet. Be the first to post!';

  @override
  String get like => 'Like';

  @override
  String get comment => 'Comment';

  @override
  String get comments => 'Comments';

  @override
  String likeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count likes',
      one: '1 like',
    );
    return '$_temp0';
  }

  @override
  String commentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comments',
      one: '1 comment',
    );
    return '$_temp0';
  }

  @override
  String get commentsEmpty => 'No comments yet. Be the first to comment!';

  @override
  String get writeComment => 'Write a comment';

  @override
  String get sendButton => 'Send';

  @override
  String get reply => 'Reply';

  @override
  String replyingTo(String name) {
    return 'Replying to $name';
  }

  @override
  String get cancelReply => 'Cancel reply';

  @override
  String viewReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'View $count replies',
      one: 'View 1 reply',
    );
    return '$_temp0';
  }

  @override
  String get viewMoreReplies => 'View more replies';

  @override
  String get tagEmpty => 'No posts with this tag yet.';

  @override
  String trendingIn(String city) {
    return 'Trending in $city';
  }

  @override
  String get addPhotos => 'Add photos';

  @override
  String get removePhoto => 'Remove photo';

  @override
  String photoLimitReached(int count) {
    return '$count photos added (the most)';
  }

  @override
  String photoOfCount(int current, int total) {
    return 'Photo $current of $total';
  }

  @override
  String get postedJustNow => 'Just now';

  @override
  String postedMinutesAgo(int minutes) {
    return '$minutes min ago';
  }

  @override
  String postedHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String postedDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get errorPostingTooFast =>
      'You are posting too fast. Wait a little and try again.';

  @override
  String get moreOptions => 'More';

  @override
  String get reportPost => 'Report post';

  @override
  String get reportComment => 'Report comment';

  @override
  String get reportWhy => 'Why are you reporting this?';

  @override
  String get reportReasonSpam => 'Spam';

  @override
  String get reportReasonScam => 'Fake or fraud';

  @override
  String get reportReasonAbuse => 'Abuse or hate';

  @override
  String get reportReasonAdult => 'Nudity or sexual';

  @override
  String get reportReasonOther => 'Something else';

  @override
  String get reportSent => 'Thanks. Our team will check it within 24 hours.';

  @override
  String get chatsEmpty =>
      'No chats yet. Open someone\'s profile and tap Message.';

  @override
  String get messageButton => 'Message';

  @override
  String get chatHint => 'Type a message';

  @override
  String get chatEmpty => 'No messages yet. Say hello!';

  @override
  String chatPreviewMine(String message) {
    return 'You: $message';
  }

  @override
  String chatUnreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread messages',
      one: '1 unread message',
    );
    return '$_temp0';
  }

  @override
  String get messageSending => 'Sending';

  @override
  String get messageSentLabel => 'Sent';

  @override
  String get messageNotSent => 'Not sent. Tap to try again.';

  @override
  String get chatPartnerGone => 'This account was deleted.';

  @override
  String get connectButton => 'Connect';

  @override
  String get requestedButton => 'Requested';

  @override
  String get acceptButton => 'Accept';

  @override
  String get connectedButton => 'Connected';

  @override
  String get declineButton => 'Delete';

  @override
  String get followButton => 'Follow';

  @override
  String get followingButton => 'Following';

  @override
  String get companiesInYourCity => 'Companies in your city';

  @override
  String get noCityCompanies => 'No companies from your city yet.';

  @override
  String companyFollowers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count followers',
      one: '1 follower',
    );
    return '$_temp0';
  }

  @override
  String get companyProjects => 'Projects';

  @override
  String get companyNoProjects => 'No projects yet.';

  @override
  String get companyNotFound => 'This company is no longer on ProCap.';

  @override
  String get exploreCities => 'Explore cities';

  @override
  String get companiesTab => 'Companies';

  @override
  String get projectsTab => 'Projects';

  @override
  String get noCityProjects => 'No projects in this city yet.';

  @override
  String get portfolio => 'Portfolio';

  @override
  String get addToPortfolio => 'Add to portfolio';

  @override
  String get removeFromPortfolio => 'Remove';

  @override
  String get portfolioRemoved => 'Removed from portfolio';

  @override
  String get portfolioProject => 'Project';

  @override
  String get portfolioAchievement => 'Achievement';

  @override
  String get portfolioTitleLabel => 'Name';

  @override
  String get portfolioYearLabel => 'Year (optional)';

  @override
  String get portfolioDetailLabel => 'A line about it (optional)';

  @override
  String get portfolioInvalid =>
      'Add a name, and a year like 2024 if you give one.';

  @override
  String get showMore => 'Show more';

  @override
  String get friendsMap => 'Friends map';

  @override
  String get friendsMapHint =>
      'See which area your connections are in, and let them see yours. Only an area about a kilometre wide is shared, never your exact place.';

  @override
  String get allowLocation => 'Allow location';

  @override
  String get noFriendsOnMap => 'None of your connections share their area yet.';

  @override
  String get hideMyArea => 'Hide my area from…';

  @override
  String get hiddenOnMap => 'Hidden from them';

  @override
  String get companyOffers => 'Offers and targets';

  @override
  String get offerIncentive => 'Incentive';

  @override
  String get offerTarget => 'Target';

  @override
  String offerTill(String date) {
    return 'Till $date';
  }

  @override
  String get imInButton => 'I\'m in';

  @override
  String get youAreInButton => 'You\'re in';

  @override
  String get requestsFromCompanies => 'Requests from companies';

  @override
  String get companyRequestsEmpty => 'No requests from companies.';

  @override
  String get requestDeleted => 'Request deleted';

  @override
  String notifyContactRequest(String name) {
    return '$name from a company sent you an offer. Tap to see it';
  }

  @override
  String get removeConnection => 'Remove connection';

  @override
  String get requestCancelled => 'Request cancelled';

  @override
  String get undo => 'Undo';

  @override
  String get myNetwork => 'My network';

  @override
  String get connectionRequests => 'Requests';

  @override
  String get peopleYouMayKnow => 'People you may know';

  @override
  String get myConnections => 'My connections';

  @override
  String get noConnections =>
      'No connections yet. Connect with people you may know.';

  @override
  String get noSuggestions => 'No suggestions right now.';

  @override
  String get errorStrangerChatLimit =>
      'You can start 5 chats with people you are not connected to. Connect with this person to chat.';

  @override
  String get reportMessage => 'Report message';

  @override
  String get messageDelivered => 'Delivered';

  @override
  String get messageRead => 'Read';

  @override
  String get newGroup => 'New group';

  @override
  String get groupName => 'Group name';

  @override
  String get createGroup => 'Create group';

  @override
  String get chooseMembers => 'Choose people';

  @override
  String get groupMembers => 'Members';

  @override
  String get groupAdmin => 'Admin';

  @override
  String get addPeople => 'Add people';

  @override
  String get removeFromGroup => 'Remove';

  @override
  String get leaveGroup => 'Leave group';

  @override
  String get addButton => 'Add';

  @override
  String get errorNotConnected =>
      'You can only add people you are connected with.';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsEmpty => 'No notifications yet.';

  @override
  String get someone => 'Someone';

  @override
  String notifyPostLiked(String name) {
    return '$name liked your post';
  }

  @override
  String notifyPostCommented(String name) {
    return '$name commented on your post';
  }

  @override
  String notifyCommentReplied(String name) {
    return '$name replied to your comment';
  }

  @override
  String notifyConnectionRequested(String name) {
    return '$name wants to connect with you';
  }

  @override
  String notifyConnectionAccepted(String name) {
    return '$name accepted your request';
  }

  @override
  String get notifyGeneral => 'You have a new update';

  @override
  String get notifyContentRemoved =>
      'We removed something you shared because it broke the ProCap rules';

  @override
  String get notifyModerationWarning =>
      'Warning: something you shared broke the ProCap rules. Three warnings close your account';

  @override
  String get notifyVerificationApproved =>
      'You are RERA verified. Your tick now shows everywhere';

  @override
  String get notifyVerificationRejected =>
      'Your RERA check was not approved. Tap to see why and send again';

  @override
  String get notifySettingLikes => 'Likes on my posts';

  @override
  String get notifySettingComments => 'Comments on my posts';

  @override
  String get notifySettingReplies => 'Replies to my comments';

  @override
  String get notifySettingRequests => 'Connection requests';

  @override
  String get notifySettingAccepted => 'Accepted requests';

  @override
  String get sendPhoto => 'Photo';

  @override
  String get voiceButton => 'Voice';

  @override
  String get holdToRecord =>
      'Hold the Voice button while you speak, then let go to send.';

  @override
  String get releaseToSend => 'Let go to send';

  @override
  String get microphoneNeeded =>
      'Allow the microphone in your phone\'s settings to send voice messages.';

  @override
  String get chatPhoto => 'Photo';

  @override
  String get chatVoiceMessage => 'Voice message';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get groups => 'Groups';

  @override
  String get myGroups => 'My groups';

  @override
  String get noGroupsYet =>
      'You are not in any group yet. Join one below or create your own.';

  @override
  String groupsInCity(String city) {
    return 'Groups in $city';
  }

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String upvoteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count upvotes',
      one: '1 upvote',
    );
    return '$_temp0';
  }

  @override
  String replyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count replies',
      one: '1 reply',
    );
    return '$_temp0';
  }

  @override
  String get newThread => 'New thread';

  @override
  String get addSubGroup => 'Add sub-group';

  @override
  String get joinGroup => 'Join group';

  @override
  String get joinToRead => 'Join the group to read and start threads.';

  @override
  String get noThreadsYet => 'No threads yet. Start the first one!';

  @override
  String get noRepliesYet => 'No replies yet.';

  @override
  String get replyPostedBelow => 'Reply posted. Scroll down to see it.';

  @override
  String get writeReply => 'Write a reply';

  @override
  String get groupDescription => 'About the group (optional)';

  @override
  String get threadTitle => 'Your question or topic';

  @override
  String get threadDetails => 'Details (optional)';

  @override
  String get errorRemovedFromGroup => 'An admin removed you from this group.';

  @override
  String get shareButton => 'Share';

  @override
  String get shareMyProfile => 'Share my profile';

  @override
  String get shareCardProfile => 'Real estate professional on ProCap';

  @override
  String get shareCardCertificate => 'Earned a certificate in';

  @override
  String get shareCardBadge => 'Unlocked the badge';

  @override
  String get shareCardScore => 'New score';

  @override
  String get shareCardFooter =>
      'Scan to see my profile. Get your own on ProCap.';

  @override
  String get shareCardMessage => 'See my ProCap profile:';

  @override
  String get showOnWebTitle => 'Show my profile on the web';

  @override
  String get showOnWebDetail =>
      'Anyone with your link sees your name, photo, city, company, skills and verified tick. Never your phone number.';

  @override
  String get deleteAccount => 'Delete my account';

  @override
  String get deleteAccountWhat =>
      'Your profile, posts, comments, messages and connections disappear from ProCap at once.';

  @override
  String get deleteAccountUndo =>
      'Changed your mind? Sign in again within 30 days and restore everything. After 30 days it is gone for good.';

  @override
  String get accountDeletedTitle => 'You deleted your account';

  @override
  String accountDeletedDetail(String day) {
    return 'It will be removed for good on $day. Restore it to carry on where you left off.';
  }

  @override
  String get restoreAccount => 'Restore my account';

  @override
  String get downloadMyData => 'Download my data';

  @override
  String get dataExportMessage => 'My ProCap data';
}
