import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'ProCap'**
  String get appName;

  /// No description provided for @tabHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// No description provided for @tabLearn.
  ///
  /// In en, this message translates to:
  /// **'Learn'**
  String get tabLearn;

  /// No description provided for @tabPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get tabPlay;

  /// No description provided for @tabChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get tabChat;

  /// No description provided for @tabProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get tabProfile;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;

  /// Settings heading for choosing light or dark colours.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// Follow the phone's light or dark setting.
  ///
  /// In en, this message translates to:
  /// **'Phone setting'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your mobile number'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We will send a 6-digit code by SMS.'**
  String get loginSubtitle;

  /// No description provided for @phoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get phoneLabel;

  /// No description provided for @getCode.
  ///
  /// In en, this message translates to:
  /// **'Get code'**
  String get getCode;

  /// No description provided for @codeTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get codeTitle;

  /// No description provided for @codeSentTo.
  ///
  /// In en, this message translates to:
  /// **'Sent by SMS to {phone}'**
  String codeSentTo(String phone);

  /// No description provided for @codeLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get codeLabel;

  /// No description provided for @continueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// No description provided for @changeNumber.
  ///
  /// In en, this message translates to:
  /// **'Change number'**
  String get changeNumber;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Send the code again'**
  String get resendCode;

  /// No description provided for @resendIn.
  ///
  /// In en, this message translates to:
  /// **'Send again in {seconds} seconds'**
  String resendIn(int seconds);

  /// No description provided for @codeSentAgain.
  ///
  /// In en, this message translates to:
  /// **'New code sent'**
  String get codeSentAgain;

  /// No description provided for @errorWrongCode.
  ///
  /// In en, this message translates to:
  /// **'That code is not right. Check the SMS and try again.'**
  String get errorWrongCode;

  /// No description provided for @errorTooManyTries.
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Please wait a few minutes and try again.'**
  String get errorTooManyTries;

  /// No description provided for @errorAccountClosed.
  ///
  /// In en, this message translates to:
  /// **'This account was closed because it broke the ProCap rules three times.'**
  String get errorAccountClosed;

  /// No description provided for @errorNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet. Check your connection and try again.'**
  String get errorNoInternet;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @starting.
  ///
  /// In en, this message translates to:
  /// **'Getting your profile ready'**
  String get starting;

  /// No description provided for @profileUnavailable.
  ///
  /// In en, this message translates to:
  /// **'We could not load your profile.'**
  String get profileUnavailable;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @onboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Tell us about you'**
  String get onboardingTitle;

  /// No description provided for @onboardingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Other associates and companies will see this.'**
  String get onboardingSubtitle;

  /// No description provided for @addPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get addPhoto;

  /// No description provided for @changePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get changePhoto;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get takePhoto;

  /// No description provided for @choosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get choosePhoto;

  /// No description provided for @fullNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get fullNameLabel;

  /// No description provided for @cityLabel.
  ///
  /// In en, this message translates to:
  /// **'Your city'**
  String get cityLabel;

  /// No description provided for @companyLabel.
  ///
  /// In en, this message translates to:
  /// **'Company you work with (optional)'**
  String get companyLabel;

  /// No description provided for @confirmAdult.
  ///
  /// In en, this message translates to:
  /// **'I am 18 years or older'**
  String get confirmAdult;

  /// No description provided for @photoNotSupported.
  ///
  /// In en, this message translates to:
  /// **'This photo type is not supported. Please choose another photo.'**
  String get photoNotSupported;

  /// No description provided for @cityJaipur.
  ///
  /// In en, this message translates to:
  /// **'Jaipur'**
  String get cityJaipur;

  /// No description provided for @cityJodhpur.
  ///
  /// In en, this message translates to:
  /// **'Jodhpur'**
  String get cityJodhpur;

  /// No description provided for @cityUdaipur.
  ///
  /// In en, this message translates to:
  /// **'Udaipur'**
  String get cityUdaipur;

  /// No description provided for @cityKota.
  ///
  /// In en, this message translates to:
  /// **'Kota'**
  String get cityKota;

  /// No description provided for @cityAjmer.
  ///
  /// In en, this message translates to:
  /// **'Ajmer'**
  String get cityAjmer;

  /// No description provided for @cityBhiwadi.
  ///
  /// In en, this message translates to:
  /// **'Bhiwadi'**
  String get cityBhiwadi;

  /// No description provided for @cityOther.
  ///
  /// In en, this message translates to:
  /// **'Another city'**
  String get cityOther;

  /// No description provided for @privacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your privacy'**
  String get privacyTitle;

  /// No description provided for @privacyIntro.
  ///
  /// In en, this message translates to:
  /// **'You decide how ProCap uses your information. You can change this any time in Profile.'**
  String get privacyIntro;

  /// No description provided for @consentCoreTitle.
  ///
  /// In en, this message translates to:
  /// **'I agree to ProCap keeping my profile and activity to run the app'**
  String get consentCoreTitle;

  /// No description provided for @consentCoreDetail.
  ///
  /// In en, this message translates to:
  /// **'Needed to use ProCap: your profile, teams, points and rank. Your phone number is only for signing in and is never shown to anyone unless you choose.'**
  String get consentCoreDetail;

  /// No description provided for @privacyChoicesHeading.
  ///
  /// In en, this message translates to:
  /// **'You choose'**
  String get privacyChoicesHeading;

  /// No description provided for @consentPersonalisedFeedTitle.
  ///
  /// In en, this message translates to:
  /// **'Show me posts I will like'**
  String get consentPersonalisedFeedTitle;

  /// No description provided for @consentPersonalisedFeedDetail.
  ///
  /// In en, this message translates to:
  /// **'Uses what you watch, like and search. If off, you see the newest posts.'**
  String get consentPersonalisedFeedDetail;

  /// No description provided for @consentAdTargetingTitle.
  ///
  /// In en, this message translates to:
  /// **'Show ads that match my interests'**
  String get consentAdTargetingTitle;

  /// No description provided for @consentAdTargetingDetail.
  ///
  /// In en, this message translates to:
  /// **'Uses your interests, city and rank. If off, you still see ads, but not chosen for you.'**
  String get consentAdTargetingDetail;

  /// No description provided for @consentLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Show my area to my connections'**
  String get consentLocationTitle;

  /// No description provided for @consentLocationDetail.
  ///
  /// In en, this message translates to:
  /// **'Only your area, never your exact place, and only when you open the app.'**
  String get consentLocationDetail;

  /// No description provided for @consentChatAnalysisTitle.
  ///
  /// In en, this message translates to:
  /// **'Let ProCap understand chat topics'**
  String get consentChatAnalysisTitle;

  /// No description provided for @consentChatAnalysisDetail.
  ///
  /// In en, this message translates to:
  /// **'A computer looks for topics. No person reads your chats, and companies never see them.'**
  String get consentChatAnalysisDetail;

  /// No description provided for @consentRecruiterVisibilityTitle.
  ///
  /// In en, this message translates to:
  /// **'Let companies find me for work'**
  String get consentRecruiterVisibilityTitle;

  /// No description provided for @consentRecruiterVisibilityDetail.
  ///
  /// In en, this message translates to:
  /// **'Companies see your profile, rank and certificates, never your phone number.'**
  String get consentRecruiterVisibilityDetail;

  /// No description provided for @privacyChoices.
  ///
  /// In en, this message translates to:
  /// **'Privacy choices'**
  String get privacyChoices;

  /// No description provided for @privacyCoreNote.
  ///
  /// In en, this message translates to:
  /// **'To stop ProCap keeping your profile, delete your account.'**
  String get privacyCoreNote;

  /// No description provided for @choiceNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Your choice was not saved. Please try again.'**
  String get choiceNotSaved;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @settingsHeading.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsHeading;

  /// No description provided for @skillsLabel.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get skillsLabel;

  /// No description provided for @addSkillLabel.
  ///
  /// In en, this message translates to:
  /// **'Add a skill'**
  String get addSkillLabel;

  /// No description provided for @addSkill.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addSkill;

  /// No description provided for @removeSkill.
  ///
  /// In en, this message translates to:
  /// **'Remove {skill}'**
  String removeSkill(String skill);

  /// No description provided for @skillsLimit.
  ///
  /// In en, this message translates to:
  /// **'You can add up to 10 skills.'**
  String get skillsLimit;

  /// No description provided for @educationLabel.
  ///
  /// In en, this message translates to:
  /// **'Education (optional)'**
  String get educationLabel;

  /// No description provided for @experienceLabel.
  ///
  /// In en, this message translates to:
  /// **'Years in real estate (optional)'**
  String get experienceLabel;

  /// No description provided for @experienceYears.
  ///
  /// In en, this message translates to:
  /// **'{years, plural, =0{New to real estate} =1{1 year in real estate} other{{years} years in real estate}}'**
  String experienceYears(int years);

  /// No description provided for @educationValue.
  ///
  /// In en, this message translates to:
  /// **'Studied: {education}'**
  String educationValue(String education);

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get profileSaved;

  /// No description provided for @profileNotFound.
  ///
  /// In en, this message translates to:
  /// **'This profile is not available.'**
  String get profileNotFound;

  /// No description provided for @deviceInUseTitle.
  ///
  /// In en, this message translates to:
  /// **'This phone already has a ProCap account'**
  String get deviceInUseTitle;

  /// No description provided for @deviceInUseBody.
  ///
  /// In en, this message translates to:
  /// **'Each phone can have only one ProCap account. Sign in with the number first used on this phone, or use another phone.'**
  String get deviceInUseBody;

  /// No description provided for @getVerified.
  ///
  /// In en, this message translates to:
  /// **'Get verified'**
  String get getVerified;

  /// No description provided for @verifyIntro.
  ///
  /// In en, this message translates to:
  /// **'Add your RERA registration so companies and associates can trust your profile. The verified tick appears once our team has checked it.'**
  String get verifyIntro;

  /// No description provided for @reraNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'RERA registration number'**
  String get reraNumberLabel;

  /// No description provided for @reraNumberHint.
  ///
  /// In en, this message translates to:
  /// **'For example RAJ/A/2019/1234'**
  String get reraNumberHint;

  /// No description provided for @certificatePhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo of your RERA certificate'**
  String get certificatePhoto;

  /// No description provided for @addCertificatePhoto.
  ///
  /// In en, this message translates to:
  /// **'Add certificate photo'**
  String get addCertificatePhoto;

  /// No description provided for @sendForReview.
  ///
  /// In en, this message translates to:
  /// **'Send for review'**
  String get sendForReview;

  /// No description provided for @verificationNone.
  ///
  /// In en, this message translates to:
  /// **'Add your RERA number to get the verified tick'**
  String get verificationNone;

  /// No description provided for @verificationPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for review. We check within 2 working days.'**
  String get verificationPending;

  /// No description provided for @verificationApproved.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get verificationApproved;

  /// No description provided for @reraVerified.
  ///
  /// In en, this message translates to:
  /// **'RERA verified'**
  String get reraVerified;

  /// No description provided for @verificationRejected.
  ///
  /// In en, this message translates to:
  /// **'Not approved: {reason}'**
  String verificationRejected(String reason);

  /// No description provided for @verificationTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Fix it and send again.'**
  String get verificationTryAgain;

  /// No description provided for @verificationSent.
  ///
  /// In en, this message translates to:
  /// **'Sent for review'**
  String get verificationSent;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// Main button on the Home feed and title of the screen for writing a post.
  ///
  /// In en, this message translates to:
  /// **'Write a post'**
  String get writePost;

  /// No description provided for @newPostHint.
  ///
  /// In en, this message translates to:
  /// **'What do you want to share?'**
  String get newPostHint;

  /// No description provided for @postButton.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get postButton;

  /// No description provided for @posted.
  ///
  /// In en, this message translates to:
  /// **'Posted'**
  String get posted;

  /// No description provided for @feedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No posts yet. Be the first to post!'**
  String get feedEmpty;

  /// No description provided for @like.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get like;

  /// No description provided for @comment.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get comment;

  /// No description provided for @comments.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get comments;

  /// No description provided for @likeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 like} other{{count} likes}}'**
  String likeCount(int count);

  /// No description provided for @commentCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 comment} other{{count} comments}}'**
  String commentCount(int count);

  /// No description provided for @commentsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No comments yet. Be the first to comment!'**
  String get commentsEmpty;

  /// No description provided for @writeComment.
  ///
  /// In en, this message translates to:
  /// **'Write a comment'**
  String get writeComment;

  /// No description provided for @sendButton.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get sendButton;

  /// No description provided for @reply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get reply;

  /// No description provided for @replyingTo.
  ///
  /// In en, this message translates to:
  /// **'Replying to {name}'**
  String replyingTo(String name);

  /// No description provided for @cancelReply.
  ///
  /// In en, this message translates to:
  /// **'Cancel reply'**
  String get cancelReply;

  /// No description provided for @viewReplies.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{View 1 reply} other{View {count} replies}}'**
  String viewReplies(int count);

  /// No description provided for @viewMoreReplies.
  ///
  /// In en, this message translates to:
  /// **'View more replies'**
  String get viewMoreReplies;

  /// No description provided for @tagEmpty.
  ///
  /// In en, this message translates to:
  /// **'No posts with this tag yet.'**
  String get tagEmpty;

  /// No description provided for @trendingIn.
  ///
  /// In en, this message translates to:
  /// **'Trending in {city}'**
  String trendingIn(String city);

  /// No description provided for @addPhotos.
  ///
  /// In en, this message translates to:
  /// **'Add photos'**
  String get addPhotos;

  /// No description provided for @removePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get removePhoto;

  /// No description provided for @photoLimitReached.
  ///
  /// In en, this message translates to:
  /// **'{count} photos added (the most)'**
  String photoLimitReached(int count);

  /// Which photo is shown, in the full-screen photo view and for screen readers on the feed.
  ///
  /// In en, this message translates to:
  /// **'Photo {current} of {total}'**
  String photoOfCount(int current, int total);

  /// No description provided for @postedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get postedJustNow;

  /// No description provided for @postedMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min ago'**
  String postedMinutesAgo(int minutes);

  /// No description provided for @postedHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours, plural, =1{1 hour ago} other{{hours} hours ago}}'**
  String postedHoursAgo(int hours);

  /// No description provided for @postedDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day ago} other{{days} days ago}}'**
  String postedDaysAgo(int days);

  /// No description provided for @errorPostingTooFast.
  ///
  /// In en, this message translates to:
  /// **'You are posting too fast. Wait a little and try again.'**
  String get errorPostingTooFast;

  /// No description provided for @moreOptions.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreOptions;

  /// No description provided for @reportPost.
  ///
  /// In en, this message translates to:
  /// **'Report post'**
  String get reportPost;

  /// No description provided for @reportComment.
  ///
  /// In en, this message translates to:
  /// **'Report comment'**
  String get reportComment;

  /// No description provided for @reportWhy.
  ///
  /// In en, this message translates to:
  /// **'Why are you reporting this?'**
  String get reportWhy;

  /// No description provided for @reportReasonSpam.
  ///
  /// In en, this message translates to:
  /// **'Spam'**
  String get reportReasonSpam;

  /// No description provided for @reportReasonScam.
  ///
  /// In en, this message translates to:
  /// **'Fake or fraud'**
  String get reportReasonScam;

  /// No description provided for @reportReasonAbuse.
  ///
  /// In en, this message translates to:
  /// **'Abuse or hate'**
  String get reportReasonAbuse;

  /// No description provided for @reportReasonAdult.
  ///
  /// In en, this message translates to:
  /// **'Nudity or sexual'**
  String get reportReasonAdult;

  /// No description provided for @reportReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get reportReasonOther;

  /// No description provided for @reportSent.
  ///
  /// In en, this message translates to:
  /// **'Thanks. Our team will check it within 24 hours.'**
  String get reportSent;

  /// No description provided for @chatsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No chats yet. Open someone\'s profile and tap Message.'**
  String get chatsEmpty;

  /// No description provided for @messageButton.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get messageButton;

  /// No description provided for @chatHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message'**
  String get chatHint;

  /// No description provided for @chatEmpty.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Say hello!'**
  String get chatEmpty;

  /// No description provided for @chatPreviewMine.
  ///
  /// In en, this message translates to:
  /// **'You: {message}'**
  String chatPreviewMine(String message);

  /// Screen-reader label for the unread bubble on a chat in the list.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unread message} other{{count} unread messages}}'**
  String chatUnreadCount(int count);

  /// No description provided for @messageSending.
  ///
  /// In en, this message translates to:
  /// **'Sending'**
  String get messageSending;

  /// No description provided for @messageSentLabel.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get messageSentLabel;

  /// No description provided for @messageNotSent.
  ///
  /// In en, this message translates to:
  /// **'Not sent. Tap to try again.'**
  String get messageNotSent;

  /// No description provided for @chatPartnerGone.
  ///
  /// In en, this message translates to:
  /// **'This account was deleted.'**
  String get chatPartnerGone;

  /// No description provided for @connectButton.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connectButton;

  /// No description provided for @requestedButton.
  ///
  /// In en, this message translates to:
  /// **'Requested'**
  String get requestedButton;

  /// No description provided for @acceptButton.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get acceptButton;

  /// No description provided for @connectedButton.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connectedButton;

  /// No description provided for @declineButton.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get declineButton;

  /// No description provided for @followButton.
  ///
  /// In en, this message translates to:
  /// **'Follow'**
  String get followButton;

  /// No description provided for @followingButton.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get followingButton;

  /// No description provided for @companiesInYourCity.
  ///
  /// In en, this message translates to:
  /// **'Companies in your city'**
  String get companiesInYourCity;

  /// No description provided for @noCityCompanies.
  ///
  /// In en, this message translates to:
  /// **'No companies from your city yet.'**
  String get noCityCompanies;

  /// No description provided for @companyFollowers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 follower} other{{count} followers}}'**
  String companyFollowers(int count);

  /// No description provided for @companyProjects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get companyProjects;

  /// No description provided for @companyNoProjects.
  ///
  /// In en, this message translates to:
  /// **'No projects yet.'**
  String get companyNoProjects;

  /// No description provided for @companyNotFound.
  ///
  /// In en, this message translates to:
  /// **'This company is no longer on ProCap.'**
  String get companyNotFound;

  /// No description provided for @exploreCities.
  ///
  /// In en, this message translates to:
  /// **'Explore cities'**
  String get exploreCities;

  /// No description provided for @companiesTab.
  ///
  /// In en, this message translates to:
  /// **'Companies'**
  String get companiesTab;

  /// No description provided for @projectsTab.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get projectsTab;

  /// No description provided for @noCityProjects.
  ///
  /// In en, this message translates to:
  /// **'No projects in this city yet.'**
  String get noCityProjects;

  /// No description provided for @portfolio.
  ///
  /// In en, this message translates to:
  /// **'Portfolio'**
  String get portfolio;

  /// No description provided for @addToPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Add to portfolio'**
  String get addToPortfolio;

  /// No description provided for @removeFromPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeFromPortfolio;

  /// No description provided for @portfolioRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed from portfolio'**
  String get portfolioRemoved;

  /// No description provided for @portfolioProject.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get portfolioProject;

  /// No description provided for @portfolioAchievement.
  ///
  /// In en, this message translates to:
  /// **'Achievement'**
  String get portfolioAchievement;

  /// No description provided for @portfolioTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get portfolioTitleLabel;

  /// No description provided for @portfolioYearLabel.
  ///
  /// In en, this message translates to:
  /// **'Year (optional)'**
  String get portfolioYearLabel;

  /// No description provided for @portfolioDetailLabel.
  ///
  /// In en, this message translates to:
  /// **'A line about it (optional)'**
  String get portfolioDetailLabel;

  /// No description provided for @portfolioInvalid.
  ///
  /// In en, this message translates to:
  /// **'Add a name, and a year like 2024 if you give one.'**
  String get portfolioInvalid;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get showMore;

  /// No description provided for @friendsMap.
  ///
  /// In en, this message translates to:
  /// **'Friends map'**
  String get friendsMap;

  /// No description provided for @friendsMapHint.
  ///
  /// In en, this message translates to:
  /// **'See which area your connections are in, and let them see yours. Only an area about a kilometre wide is shared, never your exact place.'**
  String get friendsMapHint;

  /// No description provided for @allowLocation.
  ///
  /// In en, this message translates to:
  /// **'Allow location'**
  String get allowLocation;

  /// No description provided for @noFriendsOnMap.
  ///
  /// In en, this message translates to:
  /// **'None of your connections share their area yet.'**
  String get noFriendsOnMap;

  /// No description provided for @hideMyArea.
  ///
  /// In en, this message translates to:
  /// **'Hide my area from…'**
  String get hideMyArea;

  /// No description provided for @hiddenOnMap.
  ///
  /// In en, this message translates to:
  /// **'Hidden from them'**
  String get hiddenOnMap;

  /// No description provided for @companyOffers.
  ///
  /// In en, this message translates to:
  /// **'Offers and targets'**
  String get companyOffers;

  /// No description provided for @offerIncentive.
  ///
  /// In en, this message translates to:
  /// **'Incentive'**
  String get offerIncentive;

  /// No description provided for @offerTarget.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get offerTarget;

  /// No description provided for @offerTill.
  ///
  /// In en, this message translates to:
  /// **'Till {date}'**
  String offerTill(String date);

  /// No description provided for @imInButton.
  ///
  /// In en, this message translates to:
  /// **'I\'m in'**
  String get imInButton;

  /// No description provided for @youAreInButton.
  ///
  /// In en, this message translates to:
  /// **'You\'re in'**
  String get youAreInButton;

  /// No description provided for @requestsFromCompanies.
  ///
  /// In en, this message translates to:
  /// **'Requests from companies'**
  String get requestsFromCompanies;

  /// No description provided for @companyRequestsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No requests from companies.'**
  String get companyRequestsEmpty;

  /// No description provided for @requestDeleted.
  ///
  /// In en, this message translates to:
  /// **'Request deleted'**
  String get requestDeleted;

  /// No description provided for @notifyContactRequest.
  ///
  /// In en, this message translates to:
  /// **'{name} from a company sent you an offer. Tap to see it'**
  String notifyContactRequest(String name);

  /// No description provided for @removeConnection.
  ///
  /// In en, this message translates to:
  /// **'Remove connection'**
  String get removeConnection;

  /// No description provided for @requestCancelled.
  ///
  /// In en, this message translates to:
  /// **'Request cancelled'**
  String get requestCancelled;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @myNetwork.
  ///
  /// In en, this message translates to:
  /// **'My network'**
  String get myNetwork;

  /// No description provided for @connectionRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get connectionRequests;

  /// No description provided for @peopleYouMayKnow.
  ///
  /// In en, this message translates to:
  /// **'People you may know'**
  String get peopleYouMayKnow;

  /// No description provided for @myConnections.
  ///
  /// In en, this message translates to:
  /// **'My connections'**
  String get myConnections;

  /// No description provided for @noConnections.
  ///
  /// In en, this message translates to:
  /// **'No connections yet. Connect with people you may know.'**
  String get noConnections;

  /// No description provided for @noSuggestions.
  ///
  /// In en, this message translates to:
  /// **'No suggestions right now.'**
  String get noSuggestions;

  /// No description provided for @errorStrangerChatLimit.
  ///
  /// In en, this message translates to:
  /// **'You can start 5 chats with people you are not connected to. Connect with this person to chat.'**
  String get errorStrangerChatLimit;

  /// No description provided for @reportMessage.
  ///
  /// In en, this message translates to:
  /// **'Report message'**
  String get reportMessage;

  /// No description provided for @messageDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get messageDelivered;

  /// No description provided for @messageRead.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get messageRead;

  /// No description provided for @newGroup.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get newGroup;

  /// No description provided for @groupName.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get groupName;

  /// No description provided for @createGroup.
  ///
  /// In en, this message translates to:
  /// **'Create group'**
  String get createGroup;

  /// No description provided for @chooseMembers.
  ///
  /// In en, this message translates to:
  /// **'Choose people'**
  String get chooseMembers;

  /// No description provided for @groupMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get groupMembers;

  /// No description provided for @groupAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get groupAdmin;

  /// No description provided for @addPeople.
  ///
  /// In en, this message translates to:
  /// **'Add people'**
  String get addPeople;

  /// No description provided for @removeFromGroup.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeFromGroup;

  /// No description provided for @leaveGroup.
  ///
  /// In en, this message translates to:
  /// **'Leave group'**
  String get leaveGroup;

  /// No description provided for @addButton.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addButton;

  /// No description provided for @errorNotConnected.
  ///
  /// In en, this message translates to:
  /// **'You can only add people you are connected with.'**
  String get errorNotConnected;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet.'**
  String get notificationsEmpty;

  /// No description provided for @someone.
  ///
  /// In en, this message translates to:
  /// **'Someone'**
  String get someone;

  /// No description provided for @notifyPostLiked.
  ///
  /// In en, this message translates to:
  /// **'{name} liked your post'**
  String notifyPostLiked(String name);

  /// No description provided for @notifyPostCommented.
  ///
  /// In en, this message translates to:
  /// **'{name} commented on your post'**
  String notifyPostCommented(String name);

  /// No description provided for @notifyCommentReplied.
  ///
  /// In en, this message translates to:
  /// **'{name} replied to your comment'**
  String notifyCommentReplied(String name);

  /// No description provided for @notifyConnectionRequested.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to connect with you'**
  String notifyConnectionRequested(String name);

  /// No description provided for @notifyConnectionAccepted.
  ///
  /// In en, this message translates to:
  /// **'{name} accepted your request'**
  String notifyConnectionAccepted(String name);

  /// No description provided for @notifyGeneral.
  ///
  /// In en, this message translates to:
  /// **'You have a new update'**
  String get notifyGeneral;

  /// No description provided for @notifyContentRemoved.
  ///
  /// In en, this message translates to:
  /// **'We removed something you shared because it broke the ProCap rules'**
  String get notifyContentRemoved;

  /// No description provided for @notifyModerationWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning: something you shared broke the ProCap rules. Three warnings close your account'**
  String get notifyModerationWarning;

  /// No description provided for @notifyVerificationApproved.
  ///
  /// In en, this message translates to:
  /// **'You are RERA verified. Your tick now shows everywhere'**
  String get notifyVerificationApproved;

  /// No description provided for @notifyVerificationRejected.
  ///
  /// In en, this message translates to:
  /// **'Your RERA check was not approved. Tap to see why and send again'**
  String get notifyVerificationRejected;

  /// No description provided for @notifySettingLikes.
  ///
  /// In en, this message translates to:
  /// **'Likes on my posts'**
  String get notifySettingLikes;

  /// No description provided for @notifySettingComments.
  ///
  /// In en, this message translates to:
  /// **'Comments on my posts'**
  String get notifySettingComments;

  /// No description provided for @notifySettingReplies.
  ///
  /// In en, this message translates to:
  /// **'Replies to my comments'**
  String get notifySettingReplies;

  /// No description provided for @notifySettingRequests.
  ///
  /// In en, this message translates to:
  /// **'Connection requests'**
  String get notifySettingRequests;

  /// No description provided for @notifySettingAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted requests'**
  String get notifySettingAccepted;

  /// No description provided for @sendPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get sendPhoto;

  /// No description provided for @voiceButton.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get voiceButton;

  /// No description provided for @holdToRecord.
  ///
  /// In en, this message translates to:
  /// **'Hold the Voice button while you speak, then let go to send.'**
  String get holdToRecord;

  /// No description provided for @releaseToSend.
  ///
  /// In en, this message translates to:
  /// **'Let go to send'**
  String get releaseToSend;

  /// No description provided for @microphoneNeeded.
  ///
  /// In en, this message translates to:
  /// **'Allow the microphone in your phone\'s settings to send voice messages.'**
  String get microphoneNeeded;

  /// No description provided for @chatPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get chatPhoto;

  /// No description provided for @chatVoiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get chatVoiceMessage;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @groups.
  ///
  /// In en, this message translates to:
  /// **'Groups'**
  String get groups;

  /// No description provided for @myGroups.
  ///
  /// In en, this message translates to:
  /// **'My groups'**
  String get myGroups;

  /// No description provided for @noGroupsYet.
  ///
  /// In en, this message translates to:
  /// **'You are not in any group yet. Join one below or create your own.'**
  String get noGroupsYet;

  /// No description provided for @groupsInCity.
  ///
  /// In en, this message translates to:
  /// **'Groups in {city}'**
  String groupsInCity(String city);

  /// No description provided for @memberCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 member} other{{count} members}}'**
  String memberCount(int count);

  /// No description provided for @upvoteCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 upvote} other{{count} upvotes}}'**
  String upvoteCount(int count);

  /// No description provided for @replyCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reply} other{{count} replies}}'**
  String replyCount(int count);

  /// No description provided for @newThread.
  ///
  /// In en, this message translates to:
  /// **'New thread'**
  String get newThread;

  /// No description provided for @addSubGroup.
  ///
  /// In en, this message translates to:
  /// **'Add sub-group'**
  String get addSubGroup;

  /// No description provided for @joinGroup.
  ///
  /// In en, this message translates to:
  /// **'Join group'**
  String get joinGroup;

  /// No description provided for @joinToRead.
  ///
  /// In en, this message translates to:
  /// **'Join the group to read and start threads.'**
  String get joinToRead;

  /// No description provided for @noThreadsYet.
  ///
  /// In en, this message translates to:
  /// **'No threads yet. Start the first one!'**
  String get noThreadsYet;

  /// No description provided for @noRepliesYet.
  ///
  /// In en, this message translates to:
  /// **'No replies yet.'**
  String get noRepliesYet;

  /// No description provided for @replyPostedBelow.
  ///
  /// In en, this message translates to:
  /// **'Reply posted. Scroll down to see it.'**
  String get replyPostedBelow;

  /// No description provided for @writeReply.
  ///
  /// In en, this message translates to:
  /// **'Write a reply'**
  String get writeReply;

  /// No description provided for @groupDescription.
  ///
  /// In en, this message translates to:
  /// **'About the group (optional)'**
  String get groupDescription;

  /// No description provided for @threadTitle.
  ///
  /// In en, this message translates to:
  /// **'Your question or topic'**
  String get threadTitle;

  /// No description provided for @threadDetails.
  ///
  /// In en, this message translates to:
  /// **'Details (optional)'**
  String get threadDetails;

  /// No description provided for @errorRemovedFromGroup.
  ///
  /// In en, this message translates to:
  /// **'An admin removed you from this group.'**
  String get errorRemovedFromGroup;

  /// No description provided for @shareButton.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareButton;

  /// No description provided for @shareMyProfile.
  ///
  /// In en, this message translates to:
  /// **'Share my profile'**
  String get shareMyProfile;

  /// No description provided for @shareCardProfile.
  ///
  /// In en, this message translates to:
  /// **'Real estate professional on ProCap'**
  String get shareCardProfile;

  /// No description provided for @shareCardCertificate.
  ///
  /// In en, this message translates to:
  /// **'Earned a certificate in'**
  String get shareCardCertificate;

  /// No description provided for @shareCardBadge.
  ///
  /// In en, this message translates to:
  /// **'Unlocked the badge'**
  String get shareCardBadge;

  /// No description provided for @shareCardScore.
  ///
  /// In en, this message translates to:
  /// **'New score'**
  String get shareCardScore;

  /// No description provided for @shareCardFooter.
  ///
  /// In en, this message translates to:
  /// **'Scan to see my profile. Get your own on ProCap.'**
  String get shareCardFooter;

  /// No description provided for @shareCardMessage.
  ///
  /// In en, this message translates to:
  /// **'See my ProCap profile:'**
  String get shareCardMessage;

  /// No description provided for @showOnWebTitle.
  ///
  /// In en, this message translates to:
  /// **'Show my profile on the web'**
  String get showOnWebTitle;

  /// No description provided for @showOnWebDetail.
  ///
  /// In en, this message translates to:
  /// **'Anyone with your link sees your name, photo, city, company, skills and verified tick. Never your phone number.'**
  String get showOnWebDetail;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountWhat.
  ///
  /// In en, this message translates to:
  /// **'Your profile, posts, comments, messages and connections disappear from ProCap at once.'**
  String get deleteAccountWhat;

  /// No description provided for @deleteAccountUndo.
  ///
  /// In en, this message translates to:
  /// **'Changed your mind? Sign in again within 30 days and restore everything. After 30 days it is gone for good.'**
  String get deleteAccountUndo;

  /// No description provided for @accountDeletedTitle.
  ///
  /// In en, this message translates to:
  /// **'You deleted your account'**
  String get accountDeletedTitle;

  /// No description provided for @accountDeletedDetail.
  ///
  /// In en, this message translates to:
  /// **'It will be removed for good on {day}. Restore it to carry on where you left off.'**
  String accountDeletedDetail(String day);

  /// No description provided for @restoreAccount.
  ///
  /// In en, this message translates to:
  /// **'Restore my account'**
  String get restoreAccount;

  /// No description provided for @downloadMyData.
  ///
  /// In en, this message translates to:
  /// **'Download my data'**
  String get downloadMyData;

  /// No description provided for @dataExportMessage.
  ///
  /// In en, this message translates to:
  /// **'My ProCap data'**
  String get dataExportMessage;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
