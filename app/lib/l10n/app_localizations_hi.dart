// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appName => 'ProCap';

  @override
  String get tabHome => 'होम';

  @override
  String get tabLearn => 'सीखें';

  @override
  String get tabPlay => 'खेलें';

  @override
  String get tabChat => 'चैट';

  @override
  String get tabProfile => 'प्रोफ़ाइल';

  @override
  String get comingSoon => 'जल्द आ रहा है';

  @override
  String get appearance => 'दिखावट';

  @override
  String get themeSystem => 'फ़ोन की सेटिंग';

  @override
  String get themeLight => 'हल्का';

  @override
  String get themeDark => 'गहरा';

  @override
  String get loginTitle => 'अपना मोबाइल नंबर डालें';

  @override
  String get loginSubtitle => 'हम SMS से 6 अंकों का कोड भेजेंगे।';

  @override
  String get phoneLabel => 'मोबाइल नंबर';

  @override
  String get getCode => 'कोड पाएँ';

  @override
  String get codeTitle => 'कोड डालें';

  @override
  String codeSentTo(String phone) {
    return '$phone पर SMS से भेजा गया';
  }

  @override
  String get codeLabel => '6 अंकों का कोड';

  @override
  String get continueButton => 'आगे बढ़ें';

  @override
  String get changeNumber => 'नंबर बदलें';

  @override
  String get resendCode => 'कोड फिर से भेजें';

  @override
  String resendIn(int seconds) {
    return '$seconds सेकंड में फिर से भेजें';
  }

  @override
  String get codeSentAgain => 'नया कोड भेजा गया';

  @override
  String get errorWrongCode =>
      'यह कोड सही नहीं है। SMS देखें और फिर से कोशिश करें।';

  @override
  String get errorTooManyTries =>
      'बहुत बार कोशिश हो गई। कुछ मिनट रुककर फिर से कोशिश करें।';

  @override
  String get errorAccountClosed =>
      'ProCap के नियम तीन बार तोड़ने की वजह से यह अकाउंट बंद कर दिया गया है।';

  @override
  String get errorNoInternet =>
      'इंटरनेट नहीं है। कनेक्शन जाँचें और फिर से कोशिश करें।';

  @override
  String get errorGeneric => 'कुछ गड़बड़ हो गई। फिर से कोशिश करें।';

  @override
  String get signOut => 'साइन आउट';

  @override
  String get starting => 'आपकी प्रोफ़ाइल तैयार हो रही है';

  @override
  String get profileUnavailable => 'आपकी प्रोफ़ाइल लोड नहीं हो पाई।';

  @override
  String get tryAgain => 'फिर से कोशिश करें';

  @override
  String get onboardingTitle => 'अपने बारे में बताएँ';

  @override
  String get onboardingSubtitle => 'दूसरे एसोसिएट और कंपनियाँ यह देखेंगे।';

  @override
  String get addPhoto => 'फ़ोटो जोड़ें';

  @override
  String get changePhoto => 'फ़ोटो बदलें';

  @override
  String get takePhoto => 'फ़ोटो खींचें';

  @override
  String get choosePhoto => 'गैलरी से चुनें';

  @override
  String get fullNameLabel => 'आपका नाम';

  @override
  String get cityLabel => 'आपका शहर';

  @override
  String get companyLabel => 'आप किस कंपनी के साथ काम करते हैं (ज़रूरी नहीं)';

  @override
  String get confirmAdult => 'मेरी उम्र 18 साल या उससे ज़्यादा है';

  @override
  String get photoNotSupported =>
      'यह फ़ोटो नहीं चल सकती। कोई दूसरी फ़ोटो चुनें।';

  @override
  String get cityJaipur => 'जयपुर';

  @override
  String get cityJodhpur => 'जोधपुर';

  @override
  String get cityUdaipur => 'उदयपुर';

  @override
  String get cityKota => 'कोटा';

  @override
  String get cityAjmer => 'अजमेर';

  @override
  String get cityBhiwadi => 'भिवाड़ी';

  @override
  String get cityOther => 'कोई दूसरा शहर';

  @override
  String get privacyTitle => 'आपकी प्राइवेसी';

  @override
  String get privacyIntro =>
      'ProCap आपकी जानकारी कैसे इस्तेमाल करे, यह आप तय करते हैं। प्रोफ़ाइल में जाकर इसे कभी भी बदल सकते हैं।';

  @override
  String get consentCoreTitle =>
      'मैं ऐप चलाने के लिए ProCap को अपनी प्रोफ़ाइल और गतिविधि रखने की अनुमति देता/देती हूँ';

  @override
  String get consentCoreDetail =>
      'ProCap इस्तेमाल करने के लिए ज़रूरी: आपकी प्रोफ़ाइल, टीमें, पॉइंट और रैंक। आपका फ़ोन नंबर सिर्फ़ साइन इन के लिए है, आपकी मर्ज़ी के बिना किसी को नहीं दिखेगा।';

  @override
  String get privacyChoicesHeading => 'आपकी पसंद';

  @override
  String get consentPersonalisedFeedTitle => 'मुझे मेरी पसंद की पोस्ट दिखाएँ';

  @override
  String get consentPersonalisedFeedDetail =>
      'आप क्या देखते, लाइक करते और खोजते हैं, उसका इस्तेमाल होता है। बंद करने पर सबसे नई पोस्ट दिखेंगी।';

  @override
  String get consentAdTargetingTitle => 'मेरी रुचि के विज्ञापन दिखाएँ';

  @override
  String get consentAdTargetingDetail =>
      'आपकी रुचि, शहर और रैंक का इस्तेमाल होता है। बंद करने पर भी विज्ञापन दिखेंगे, पर आपके लिए चुने हुए नहीं।';

  @override
  String get consentLocationTitle => 'मेरे कनेक्शन को मेरा इलाका दिखाएँ';

  @override
  String get consentLocationDetail =>
      'सिर्फ़ आपका इलाका, आपकी सही जगह कभी नहीं, और सिर्फ़ जब आप ऐप खोलें।';

  @override
  String get consentChatAnalysisTitle => 'ProCap को चैट के विषय समझने दें';

  @override
  String get consentChatAnalysisDetail =>
      'कंप्यूटर सिर्फ़ विषय पहचानता है। कोई इंसान आपकी चैट नहीं पढ़ता, और कंपनियाँ इन्हें कभी नहीं देखतीं।';

  @override
  String get consentRecruiterVisibilityTitle =>
      'कंपनियों को काम के लिए मुझे ढूँढने दें';

  @override
  String get consentRecruiterVisibilityDetail =>
      'कंपनियाँ आपकी प्रोफ़ाइल, रैंक और सर्टिफ़िकेट देखती हैं, आपका फ़ोन नंबर कभी नहीं।';

  @override
  String get privacyChoices => 'प्राइवेसी की पसंद';

  @override
  String get privacyCoreNote =>
      'ProCap से अपनी प्रोफ़ाइल हटवाने के लिए अपना अकाउंट डिलीट करें।';

  @override
  String get choiceNotSaved => 'आपकी पसंद सेव नहीं हुई। फिर से कोशिश करें।';

  @override
  String get editProfile => 'प्रोफ़ाइल बदलें';

  @override
  String get save => 'सेव करें';

  @override
  String get settingsHeading => 'सेटिंग';

  @override
  String get skillsLabel => 'हुनर';

  @override
  String get addSkillLabel => 'हुनर जोड़ें';

  @override
  String get addSkill => 'जोड़ें';

  @override
  String removeSkill(String skill) {
    return '$skill हटाएँ';
  }

  @override
  String get skillsLimit => 'आप ज़्यादा से ज़्यादा 10 हुनर जोड़ सकते हैं।';

  @override
  String get educationLabel => 'पढ़ाई (ज़रूरी नहीं)';

  @override
  String get experienceLabel => 'रियल एस्टेट में कितने साल (ज़रूरी नहीं)';

  @override
  String experienceYears(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: 'रियल एस्टेट में $years साल',
      one: 'रियल एस्टेट में 1 साल',
      zero: 'रियल एस्टेट में नए',
    );
    return '$_temp0';
  }

  @override
  String educationValue(String education) {
    return 'पढ़ाई: $education';
  }

  @override
  String get profileSaved => 'प्रोफ़ाइल सेव हो गई';

  @override
  String get profileNotFound => 'यह प्रोफ़ाइल उपलब्ध नहीं है।';

  @override
  String get deviceInUseTitle => 'इस फ़ोन पर पहले से एक ProCap अकाउंट है';

  @override
  String get deviceInUseBody =>
      'एक फ़ोन पर सिर्फ़ एक ProCap अकाउंट हो सकता है। इस फ़ोन पर पहली बार इस्तेमाल हुए नंबर से साइन इन करें, या दूसरा फ़ोन इस्तेमाल करें।';

  @override
  String get getVerified => 'वेरिफ़ाई करवाएँ';

  @override
  String get verifyIntro =>
      'अपना RERA रजिस्ट्रेशन जोड़ें ताकि कंपनियाँ और एसोसिएट आपकी प्रोफ़ाइल पर भरोसा कर सकें। हमारी टीम के जाँचने के बाद वेरिफ़ाइड का निशान दिखेगा।';

  @override
  String get reraNumberLabel => 'RERA रजिस्ट्रेशन नंबर';

  @override
  String get reraNumberHint => 'जैसे RAJ/A/2019/1234';

  @override
  String get certificatePhoto => 'आपके RERA सर्टिफ़िकेट की फ़ोटो';

  @override
  String get addCertificatePhoto => 'सर्टिफ़िकेट की फ़ोटो जोड़ें';

  @override
  String get sendForReview => 'जाँच के लिए भेजें';

  @override
  String get verificationNone =>
      'वेरिफ़ाइड निशान पाने के लिए अपना RERA नंबर जोड़ें';

  @override
  String get verificationPending =>
      'जाँच बाकी है। हम 2 कामकाजी दिनों में जाँचते हैं।';

  @override
  String get verificationApproved => 'वेरिफ़ाइड';

  @override
  String get reraVerified => 'RERA वेरिफ़ाइड';

  @override
  String verificationRejected(String reason) {
    return 'मंज़ूर नहीं हुआ: $reason';
  }

  @override
  String get verificationTryAgain => 'ठीक करके फिर से भेजें।';

  @override
  String get verificationSent => 'जाँच के लिए भेज दिया';

  @override
  String get loading => 'लोड हो रहा है';

  @override
  String get writePost => 'पोस्ट लिखें';

  @override
  String get newPostHint => 'आप क्या शेयर करना चाहते हैं?';

  @override
  String get postButton => 'पोस्ट करें';

  @override
  String get posted => 'पोस्ट हो गई';

  @override
  String get feedEmpty => 'अभी कोई पोस्ट नहीं है। सबसे पहले आप पोस्ट करें!';

  @override
  String get like => 'लाइक';

  @override
  String get comment => 'कमेंट';

  @override
  String get comments => 'कमेंट';

  @override
  String likeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count लाइक',
      one: '1 लाइक',
    );
    return '$_temp0';
  }

  @override
  String commentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count कमेंट',
      one: '1 कमेंट',
    );
    return '$_temp0';
  }

  @override
  String get commentsEmpty => 'अभी कोई कमेंट नहीं है। सबसे पहले आप कमेंट करें!';

  @override
  String get writeComment => 'कमेंट लिखें';

  @override
  String get sendButton => 'भेजें';

  @override
  String get reply => 'जवाब दें';

  @override
  String replyingTo(String name) {
    return '$name को जवाब';
  }

  @override
  String get cancelReply => 'जवाब रद्द करें';

  @override
  String viewReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count जवाब देखें',
      one: '1 जवाब देखें',
    );
    return '$_temp0';
  }

  @override
  String get viewMoreReplies => 'और जवाब देखें';

  @override
  String get tagEmpty => 'इस टैग वाली अभी कोई पोस्ट नहीं है।';

  @override
  String trendingIn(String city) {
    return '$city में ट्रेंडिंग';
  }

  @override
  String get addPhotos => 'फ़ोटो जोड़ें';

  @override
  String get removePhoto => 'फ़ोटो हटाएँ';

  @override
  String photoLimitReached(int count) {
    return '$count फ़ोटो जुड़ गईं (सबसे ज़्यादा)';
  }

  @override
  String photoOfCount(int current, int total) {
    return 'फ़ोटो $current / $total';
  }

  @override
  String get postedJustNow => 'अभी-अभी';

  @override
  String postedMinutesAgo(int minutes) {
    return '$minutes मिनट पहले';
  }

  @override
  String postedHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours घंटे पहले',
      one: '1 घंटा पहले',
    );
    return '$_temp0';
  }

  @override
  String postedDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days दिन पहले',
      one: '1 दिन पहले',
    );
    return '$_temp0';
  }

  @override
  String get errorPostingTooFast =>
      'आप बहुत जल्दी-जल्दी पोस्ट कर रहे हैं। थोड़ा रुककर फिर से कोशिश करें।';

  @override
  String get moreOptions => 'और';

  @override
  String get reportPost => 'पोस्ट की शिकायत करें';

  @override
  String get reportComment => 'कमेंट की शिकायत करें';

  @override
  String get reportWhy => 'आप इसकी शिकायत क्यों कर रहे हैं?';

  @override
  String get reportReasonSpam => 'स्पैम';

  @override
  String get reportReasonScam => 'नकली या धोखा';

  @override
  String get reportReasonAbuse => 'गाली या नफ़रत';

  @override
  String get reportReasonAdult => 'अश्लील';

  @override
  String get reportReasonOther => 'कुछ और';

  @override
  String get reportSent => 'धन्यवाद। हमारी टीम 24 घंटे में इसे जाँचेगी।';

  @override
  String get chatsEmpty =>
      'अभी कोई चैट नहीं है। किसी की प्रोफ़ाइल खोलें और मैसेज दबाएँ।';

  @override
  String get messageButton => 'मैसेज';

  @override
  String get chatHint => 'मैसेज लिखें';

  @override
  String get chatEmpty => 'अभी कोई मैसेज नहीं है। नमस्ते बोलिए!';

  @override
  String chatPreviewMine(String message) {
    return 'आप: $message';
  }

  @override
  String chatUnreadCount(int count) {
    return '$count नए मैसेज';
  }

  @override
  String get messageSending => 'भेजा जा रहा है';

  @override
  String get messageSentLabel => 'भेज दिया';

  @override
  String get messageNotSent => 'नहीं भेजा गया। फिर से भेजने के लिए दबाएँ।';

  @override
  String get chatPartnerGone => 'यह अकाउंट डिलीट हो चुका है।';

  @override
  String get connectButton => 'जुड़ें';

  @override
  String get requestedButton => 'रिक्वेस्ट भेजी';

  @override
  String get acceptButton => 'मंज़ूर करें';

  @override
  String get connectedButton => 'जुड़े हुए';

  @override
  String get declineButton => 'हटाएँ';

  @override
  String get followButton => 'फ़ॉलो करें';

  @override
  String get followingButton => 'फ़ॉलो कर रहे हैं';

  @override
  String get companiesInYourCity => 'आपके शहर की कंपनियाँ';

  @override
  String get noCityCompanies => 'आपके शहर की अभी कोई कंपनी नहीं है।';

  @override
  String companyFollowers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count फ़ॉलोअर',
      one: '1 फ़ॉलोअर',
    );
    return '$_temp0';
  }

  @override
  String get companyProjects => 'प्रोजेक्ट';

  @override
  String get companyNoProjects => 'अभी कोई प्रोजेक्ट नहीं।';

  @override
  String get companyNotFound => 'यह कंपनी अब ProCap पर नहीं है।';

  @override
  String get exploreCities => 'शहर देखें';

  @override
  String get companiesTab => 'कंपनियाँ';

  @override
  String get projectsTab => 'प्रोजेक्ट';

  @override
  String get noCityProjects => 'इस शहर में अभी कोई प्रोजेक्ट नहीं।';

  @override
  String get portfolio => 'पोर्टफ़ोलियो';

  @override
  String get addToPortfolio => 'पोर्टफ़ोलियो में जोड़ें';

  @override
  String get removeFromPortfolio => 'हटाएँ';

  @override
  String get portfolioRemoved => 'पोर्टफ़ोलियो से हटा दिया';

  @override
  String get portfolioProject => 'प्रोजेक्ट';

  @override
  String get portfolioAchievement => 'उपलब्धि';

  @override
  String get portfolioTitleLabel => 'नाम';

  @override
  String get portfolioYearLabel => 'साल (ज़रूरी नहीं)';

  @override
  String get portfolioDetailLabel => 'इसके बारे में एक लाइन (ज़रूरी नहीं)';

  @override
  String get portfolioInvalid => 'नाम लिखें, और साल दें तो 2024 जैसा लिखें।';

  @override
  String get showMore => 'और दिखाएँ';

  @override
  String get friendsMap => 'दोस्तों का मैप';

  @override
  String get friendsMapHint =>
      'देखें आपके कनेक्शन किस इलाके में हैं, और उन्हें अपना इलाका दिखाएँ। सिर्फ़ लगभग एक किलोमीटर का इलाका दिखता है, आपकी सही जगह कभी नहीं।';

  @override
  String get allowLocation => 'लोकेशन की अनुमति दें';

  @override
  String get noFriendsOnMap => 'अभी आपका कोई कनेक्शन अपना इलाका नहीं दिखा रहा।';

  @override
  String get hideMyArea => 'अपना इलाका इनसे छिपाएँ…';

  @override
  String get hiddenOnMap => 'इनसे छिपा है';

  @override
  String get companyOffers => 'ऑफ़र और टारगेट';

  @override
  String get offerIncentive => 'इंसेंटिव';

  @override
  String get offerTarget => 'टारगेट';

  @override
  String offerTill(String date) {
    return '$date तक';
  }

  @override
  String get imInButton => 'मैं शामिल हूँ';

  @override
  String get youAreInButton => 'आप शामिल हैं';

  @override
  String get requestsFromCompanies => 'कंपनियों की रिक्वेस्ट';

  @override
  String get companyRequestsEmpty => 'कंपनियों की कोई रिक्वेस्ट नहीं।';

  @override
  String get requestDeleted => 'रिक्वेस्ट हटा दी';

  @override
  String notifyContactRequest(String name) {
    return 'एक कंपनी से $name ने आपको ऑफ़र भेजा है। देखने के लिए टैप करें';
  }

  @override
  String get removeConnection => 'कनेक्शन हटाएँ';

  @override
  String get requestCancelled => 'रिक्वेस्ट रद्द हो गई';

  @override
  String get undo => 'वापस लें';

  @override
  String get myNetwork => 'मेरा नेटवर्क';

  @override
  String get connectionRequests => 'रिक्वेस्ट';

  @override
  String get peopleYouMayKnow => 'जिन्हें आप जानते होंगे';

  @override
  String get myConnections => 'मेरे कनेक्शन';

  @override
  String get noConnections =>
      'अभी कोई कनेक्शन नहीं है। जिन्हें आप जानते हैं, उनसे जुड़ें।';

  @override
  String get noSuggestions => 'अभी कोई सुझाव नहीं है।';

  @override
  String get errorStrangerChatLimit =>
      'जिनसे आप जुड़े नहीं हैं, उनसे आप 5 चैट शुरू कर सकते हैं। चैट करने के लिए इनसे जुड़ें।';

  @override
  String get reportMessage => 'मैसेज की शिकायत करें';

  @override
  String get messageDelivered => 'पहुँच गया';

  @override
  String get messageRead => 'पढ़ लिया';

  @override
  String get newGroup => 'नया ग्रुप';

  @override
  String get groupName => 'ग्रुप का नाम';

  @override
  String get createGroup => 'ग्रुप बनाएँ';

  @override
  String get chooseMembers => 'लोग चुनें';

  @override
  String get groupMembers => 'सदस्य';

  @override
  String get groupAdmin => 'एडमिन';

  @override
  String get addPeople => 'लोग जोड़ें';

  @override
  String get removeFromGroup => 'हटाएँ';

  @override
  String get leaveGroup => 'ग्रुप छोड़ें';

  @override
  String get addButton => 'जोड़ें';

  @override
  String get errorNotConnected =>
      'आप सिर्फ़ उन्हीं को जोड़ सकते हैं जिनसे आप जुड़े हैं।';

  @override
  String get notifications => 'सूचनाएँ';

  @override
  String get notificationsEmpty => 'अभी कोई सूचना नहीं है।';

  @override
  String get someone => 'किसी ने';

  @override
  String notifyPostLiked(String name) {
    return '$name ने आपकी पोस्ट लाइक की';
  }

  @override
  String notifyPostCommented(String name) {
    return '$name ने आपकी पोस्ट पर कमेंट किया';
  }

  @override
  String notifyCommentReplied(String name) {
    return '$name ने आपके कमेंट का जवाब दिया';
  }

  @override
  String notifyConnectionRequested(String name) {
    return '$name आपसे जुड़ना चाहते हैं';
  }

  @override
  String notifyConnectionAccepted(String name) {
    return '$name ने आपकी रिक्वेस्ट मंज़ूर की';
  }

  @override
  String get notifyGeneral => 'आपके लिए कुछ नया है';

  @override
  String get notifyContentRemoved =>
      'आपकी शेयर की गई चीज़ ProCap के नियम तोड़ती थी, इसलिए हमने उसे हटा दिया';

  @override
  String get notifyModerationWarning =>
      'चेतावनी: आपकी शेयर की गई चीज़ ProCap के नियम तोड़ती है। तीन चेतावनी पर अकाउंट बंद हो जाता है';

  @override
  String get notifyVerificationApproved =>
      'आप RERA वेरिफ़ाइड हैं। अब आपका टिक हर जगह दिखेगा';

  @override
  String get notifyVerificationRejected =>
      'आपका RERA चेक मंज़ूर नहीं हुआ। वजह देखने और दोबारा भेजने के लिए टैप करें';

  @override
  String get notifySettingLikes => 'मेरी पोस्ट पर लाइक';

  @override
  String get notifySettingComments => 'मेरी पोस्ट पर कमेंट';

  @override
  String get notifySettingReplies => 'मेरे कमेंट पर जवाब';

  @override
  String get notifySettingRequests => 'जुड़ने की रिक्वेस्ट';

  @override
  String get notifySettingAccepted => 'मंज़ूर हुई रिक्वेस्ट';

  @override
  String get sendPhoto => 'फ़ोटो';

  @override
  String get voiceButton => 'आवाज़';

  @override
  String get holdToRecord =>
      'बोलते समय आवाज़ वाला बटन दबाए रखें, फिर भेजने के लिए छोड़ दें।';

  @override
  String get releaseToSend => 'भेजने के लिए छोड़ें';

  @override
  String get microphoneNeeded =>
      'आवाज़ वाले मैसेज भेजने के लिए फ़ोन की सेटिंग में माइक की अनुमति दें।';

  @override
  String get chatPhoto => 'फ़ोटो';

  @override
  String get chatVoiceMessage => 'आवाज़ वाला मैसेज';

  @override
  String get play => 'चलाएँ';

  @override
  String get pause => 'रोकें';

  @override
  String get groups => 'ग्रुप';

  @override
  String get myGroups => 'मेरे ग्रुप';

  @override
  String get noGroupsYet =>
      'आप अभी किसी ग्रुप में नहीं हैं। नीचे किसी ग्रुप से जुड़ें या अपना ग्रुप बनाएँ।';

  @override
  String groupsInCity(String city) {
    return '$city के ग्रुप';
  }

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count सदस्य',
      one: '1 सदस्य',
    );
    return '$_temp0';
  }

  @override
  String upvoteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count अपवोट',
      one: '1 अपवोट',
    );
    return '$_temp0';
  }

  @override
  String replyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count जवाब',
      one: '1 जवाब',
    );
    return '$_temp0';
  }

  @override
  String get newThread => 'नई चर्चा';

  @override
  String get addSubGroup => 'उप-ग्रुप जोड़ें';

  @override
  String get joinGroup => 'ग्रुप से जुड़ें';

  @override
  String get joinToRead => 'पढ़ने और चर्चा शुरू करने के लिए ग्रुप से जुड़ें।';

  @override
  String get noThreadsYet => 'अभी कोई चर्चा नहीं है। पहली चर्चा आप शुरू करें!';

  @override
  String get noRepliesYet => 'अभी कोई जवाब नहीं है।';

  @override
  String get replyPostedBelow => 'जवाब भेज दिया। देखने के लिए नीचे जाएँ।';

  @override
  String get writeReply => 'जवाब लिखें';

  @override
  String get groupDescription => 'ग्रुप के बारे में (ज़रूरी नहीं)';

  @override
  String get threadTitle => 'आपका सवाल या विषय';

  @override
  String get threadDetails => 'पूरी बात (ज़रूरी नहीं)';

  @override
  String get errorRemovedFromGroup => 'एडमिन ने आपको इस ग्रुप से हटा दिया है।';

  @override
  String get shareButton => 'शेयर करें';

  @override
  String get shareMyProfile => 'मेरी प्रोफ़ाइल शेयर करें';

  @override
  String get shareCardProfile => 'ProCap पर रियल एस्टेट प्रोफ़ेशनल';

  @override
  String get shareCardCertificate => 'इसमें सर्टिफ़िकेट मिला';

  @override
  String get shareCardBadge => 'यह बैज खुला';

  @override
  String get shareCardScore => 'नया स्कोर';

  @override
  String get shareCardFooter =>
      'मेरी प्रोफ़ाइल देखने के लिए स्कैन करें। अपनी प्रोफ़ाइल ProCap पर बनाएँ।';

  @override
  String get shareCardMessage => 'मेरी ProCap प्रोफ़ाइल देखें:';

  @override
  String get showOnWebTitle => 'मेरी प्रोफ़ाइल वेब पर दिखाएँ';

  @override
  String get showOnWebDetail =>
      'आपका लिंक जिसके पास है, वह आपका नाम, फ़ोटो, शहर, कंपनी, हुनर और वेरिफ़ाइड निशान देख सकता है। आपका फ़ोन नंबर कभी नहीं।';

  @override
  String get deleteAccount => 'मेरा अकाउंट डिलीट करें';

  @override
  String get deleteAccountWhat =>
      'आपकी प्रोफ़ाइल, पोस्ट, कमेंट, मैसेज और कनेक्शन ProCap से तुरंत हट जाएँगे।';

  @override
  String get deleteAccountUndo =>
      'मन बदल गया? 30 दिन के अंदर फिर से साइन इन करें और सब वापस पाएँ। 30 दिन बाद सब हमेशा के लिए हट जाएगा।';

  @override
  String get accountDeletedTitle => 'आपने अपना अकाउंट डिलीट किया है';

  @override
  String accountDeletedDetail(String day) {
    return 'यह $day को हमेशा के लिए हट जाएगा। जहाँ छोड़ा था वहीं से शुरू करने के लिए इसे वापस लाएँ।';
  }

  @override
  String get restoreAccount => 'मेरा अकाउंट वापस लाएँ';

  @override
  String get downloadMyData => 'मेरा डेटा डाउनलोड करें';

  @override
  String get dataExportMessage => 'मेरा ProCap डेटा';
}
