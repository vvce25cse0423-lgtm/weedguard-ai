import 'package:flutter/material.dart';

class AppLocalizations {
  final Locale locale;
  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const delegate = _AppLocalizationsDelegate();

  static const supportedLocales = [
    Locale('en'),
    Locale('kn'),
    Locale('hi'),
  ];

  static final Map<String, Map<String, String>> _strings = {
    // ── Common ──
    'app_name':        {'en': 'WeedGuard AI',     'kn': 'ವೀಡ್‌ಗಾರ್ಡ್ AI', 'hi': 'वीडगार्ड AI'},
    'tagline':         {'en': 'Healthier Crops · Higher Yields', 'kn': 'ಆರೋಗ್ಯಕರ ಬೆಳೆಗಳು · ಹೆಚ್ಚಿನ ಇಳುವರಿ', 'hi': 'स्वस्थ फसलें · अधिक उपज'},
    'save':            {'en': 'Save',    'kn': 'ಉಳಿಸಿ',   'hi': 'सहेजें'},
    'cancel':          {'en': 'Cancel',  'kn': 'ರದ್ದು',   'hi': 'रद्द करें'},
    'confirm':         {'en': 'Confirm', 'kn': 'ದೃಢೀಕರಿಸಿ', 'hi': 'पुष्टि करें'},
    'delete':          {'en': 'Delete',  'kn': 'ಅಳಿಸಿ',   'hi': 'हटाएं'},
    'loading':         {'en': 'Loading…', 'kn': 'ಲೋಡ್ ಆಗುತ್ತಿದೆ…', 'hi': 'लोड हो रहा है…'},
    'error':           {'en': 'Error',   'kn': 'ದೋಷ',     'hi': 'त्रुटि'},
    'retry':           {'en': 'Retry',   'kn': 'ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ', 'hi': 'पुनः प्रयास करें'},
    'back':            {'en': 'Back',    'kn': 'ಹಿಂದೆ',   'hi': 'वापस'},
    'done':            {'en': 'Done',    'kn': 'ಮುಗಿದಿದೆ', 'hi': 'हो गया'},
    'yes':             {'en': 'Yes',     'kn': 'ಹೌದು',    'hi': 'हाँ'},
    'no':              {'en': 'No',      'kn': 'ಇಲ್ಲ',     'hi': 'नहीं'},

    // ── Navigation ──
    'nav_dashboard':   {'en': 'Dashboard', 'kn': 'ಡ್ಯಾಶ್‌ಬೋರ್ಡ್', 'hi': 'डैशबोर्ड'},
    'nav_fields':      {'en': 'Fields',    'kn': 'ಹೊಲಗಳು',        'hi': 'खेत'},
    'nav_history':     {'en': 'History',   'kn': 'ಇತಿಹಾಸ',        'hi': 'इतिहास'},
    'nav_settings':    {'en': 'Settings',  'kn': 'ಸೆಟ್ಟಿಂಗ್‌ಗಳು',  'hi': 'सेटिंग्स'},

    // ── Dashboard ──
    'dashboard_greeting_morning': {'en': 'Good Morning', 'kn': 'ಶುಭ ಬೆಳಿಗ್ಗೆ', 'hi': 'सुप्रभात'},
    'dashboard_greeting_afternoon':{'en': 'Good Afternoon','kn': 'ಶುಭ ಮಧ್ಯಾಹ್ನ','hi': 'नमस्ते'},
    'dashboard_greeting_evening': {'en': 'Good Evening',  'kn': 'ಶುಭ ಸಂಜೆ',   'hi': 'शुभ संध्या'},
    'dashboard_subtitle':  {'en': "Your farm's health overview", 'kn': 'ನಿಮ್ಮ ಜಮೀನಿನ ಆರೋಗ್ಯ ಅವಲೋಕನ', 'hi': 'आपके खेत का स्वास्थ्य अवलोकन'},
    'total_fields':    {'en': 'Total Fields', 'kn': 'ಒಟ್ಟು ಹೊಲಗಳು', 'hi': 'कुल खेत'},
    'total_scans':     {'en': 'Total Scans',  'kn': 'ಒಟ್ಟು ಸ್ಕ್ಯಾನ್',  'hi': 'कुल स्कैन'},
    'weeds_detected':  {'en': 'Weeds Detected','kn': 'ಕಳೆ ಪತ್ತೆ',   'hi': 'खरपतवार मिले'},
    'recent_scans':    {'en': 'Recent Scans',  'kn': 'ಇತ್ತೀಚಿನ ಸ್ಕ್ಯಾನ್', 'hi': 'हाल के स्कैन'},
    'scan_field':      {'en': 'Scan Field',    'kn': 'ಹೊಲ ಸ್ಕ್ಯಾನ್ ಮಾಡಿ', 'hi': 'खेत स्कैन करें'},
    'view_all':        {'en': 'View All',      'kn': 'ಎಲ್ಲ ನೋಡಿ',       'hi': 'सभी देखें'},
    'no_recent_scans': {'en': 'No recent scans', 'kn': 'ಇತ್ತೀಚಿನ ಸ್ಕ್ಯಾನ್ ಇಲ್ಲ', 'hi': 'हाल के स्कैन नहीं'},

    // ── Fields ──
    'my_fields':       {'en': 'My Fields',     'kn': 'ನನ್ನ ಹೊಲಗಳು',   'hi': 'मेरे खेत'},
    'add_field':       {'en': 'Add field',     'kn': 'ಹೊಲ ಸೇರಿಸಿ',   'hi': 'खेत जोड़ें'},
    'no_fields_yet':   {'en': 'No fields yet', 'kn': 'ಯಾವುದೇ ಹೊಲಗಳಿಲ್ಲ', 'hi': 'अभी कोई खेत नहीं'},
    'no_fields_desc':  {'en': 'Add your first field to start scanning for weeds.',
                        'kn': 'ಕಳೆ ಸ್ಕ್ಯಾನ್ ಪ್ರಾರಂಭಿಸಲು ನಿಮ್ಮ ಮೊದಲ ಹೊಲ ಸೇರಿಸಿ.',
                        'hi': 'खरपतवार स्कैन शुरू करने के लिए अपना पहला खेत जोड़ें।'},
    'field_name':      {'en': 'Field Name',    'kn': 'ಹೊಲದ ಹೆಸರು',   'hi': 'खेत का नाम'},
    'crop_type':       {'en': 'Crop Type',     'kn': 'ಬೆಳೆ ವಿಧ',      'hi': 'फसल का प्रकार'},
    'email':           {'en': 'Email',         'kn': 'ಇಮೇಲ್',        'hi': 'ईमेल'},
    'password':        {'en': 'Password',      'kn': 'ಪಾಸ್‌ವರ್ಡ್',   'hi': 'पासवर्ड'},
    'field_size':      {'en': 'Field Size',    'kn': 'ಹೊಲದ ಗಾತ್ರ',   'hi': 'खेत का आकार'},
    'create_field':    {'en': 'Create Field',  'kn': 'ಹೊಲ ರಚಿಸಿ',    'hi': 'खेत बनाएं'},
    'field_info':      {'en': 'Field information', 'kn': 'ಹೊಲದ ಮಾಹಿತಿ', 'hi': 'खेत की जानकारी'},
    'location':        {'en': 'Location',          'kn': 'ಸ್ಥಳ',        'hi': 'स्थान'},
    'planting_details':{'en': 'Planting details',  'kn': 'ಬಿತ್ತನೆ ವಿವರಗಳು', 'hi': 'बुवाई का विवरण'},
    'area_hectares':   {'en': 'Area (hectares)',   'kn': 'ವಿಸ್ತೀರ್ಣ (ಹೆಕ್ಟೇರ್)', 'hi': 'क्षेत्रफल (हेक्टेयर)'},
    'location_label':  {'en': 'Location label or coordinates', 'kn': 'ಸ್ಥಳದ ವಿವರ ಅಥವಾ ನಿರ್ದೇಶಾಂಕಗಳು', 'hi': 'स्थान विवरण या निर्देशांक'},
    'planting_date':   {'en': 'Planting date',     'kn': 'ಬಿತ್ತನೆ ದಿನಾಂಕ', 'hi': 'बुवाई की तारीख'},
    'notes_optional':  {'en': 'Notes (optional)',  'kn': 'ಟಿಪ್ಪಣಿಗಳು (ಐಚ್ಛಿಕ)', 'hi': 'नोट्स (वैकल्पिक)'},
    'enter_field_name':{'en': 'Enter field name',  'kn': 'ಹೊಲದ ಹೆಸರು ನಮೂದಿಸಿ', 'hi': 'खेत का नाम दर्ज करें'},
    'enter_area':      {'en': 'Enter area in hectares', 'kn': 'ಹೆಕ್ಟೇರ್‌ನಲ್ಲಿ ವಿಸ್ತೀರ್ಣ ನಮೂದಿಸಿ', 'hi': 'हेक्टेयर में क्षेत्रफल दर्ज करें'},
    'select_date':     {'en': 'Select date',       'kn': 'ದಿನಾಂಕ ಆಯ್ಕೆಮಾಡಿ', 'hi': 'तारीख चुनें'},
    'add_notes_hint':  {'en': 'Add any additional notes…', 'kn': 'ಹೆಚ್ಚುವರಿ ಟಿಪ್ಪಣಿಗಳನ್ನು ಸೇರಿಸಿ…', 'hi': 'कोई अतिरिक्त नोट्स जोड़ें…'},
    'field_name_req':  {'en': 'Field name is required', 'kn': 'ಹೊಲದ ಹೆಸರು ಅಗತ್ಯವಿದೆ', 'hi': 'खेत का नाम आवश्यक है'},
    'save_field':      {'en': 'Save Field',        'kn': 'ಹೊಲ ಉಳಿಸಿ',    'hi': 'खेत सहेजें'},
    'save_changes':    {'en': 'Save Changes',      'kn': 'ಬದಲಾವಣೆಗಳನ್ನು ಉಳಿಸಿ', 'hi': 'बदलाव सहेजें'},
    'grow_better':     {'en': 'Grow better. Harvest smarter.', 'kn': 'ಉತ್ತಮ ಬೆಳೆ. ಬುದ್ಧಿವಂತ ಕೊಯ್ಲು.', 'hi': 'बेहतर उपज. स्मार्ट कटाई.'},

    // ── Scanner ──
    'scan_title':      {'en': 'Scan Field',       'kn': 'ಹೊಲ ಸ್ಕ್ಯಾನ್',        'hi': 'खेत स्कैन'},
    'take_photo':      {'en': 'Take Photo',        'kn': 'ಫೋಟೋ ತೆಗೆಯಿರಿ',       'hi': 'फोटो लें'},
    'choose_gallery':  {'en': 'Choose from Gallery','kn': 'ಗ್ಯಾಲರಿಯಿಂದ ಆಯ್ಕೆ',  'hi': 'गैलरी से चुनें'},
    'analyzing':       {'en': 'Analyzing image…',  'kn': 'ಚಿತ್ರ ವಿಶ್ಲೇಷಿಸಲಾಗುತ್ತಿದೆ…','hi': 'छवि विश्लेषण हो रहा है…'},
    'scan_again':      {'en': 'Scan Again',        'kn': 'ಮತ್ತೆ ಸ್ಕ್ಯಾನ್ ಮಾಡಿ',  'hi': 'फिर स्कैन करें'},

    // ── Detection Result ──
    'analysis_results':{'en': 'Analysis Results',  'kn': 'ವಿಶ್ಲೇಷಣೆ ಫಲಿತಾಂಶಗಳು', 'hi': 'विश्लेषण परिणाम'},
    'crop_identified': {'en': 'Crop Identified',   'kn': 'ಬೆಳೆ ಗುರುತಿಸಲಾಗಿದೆ',  'hi': 'फसल पहचानी गई'},
    'weeds_identified':{'en': 'Weeds Identified',  'kn': 'ಕಳೆಗಳು ಗುರುತಿಸಲಾಗಿದೆ','hi': 'खरपतवार पहचाने गए'},
    'herbicide_rec':   {'en': 'Recommended Herbicides','kn': 'ಶಿಫಾರಸು ಮಾಡಿದ ಸಸ್ಯನಾಶಕಗಳು','hi': 'अनुशंसित शाकनाशक'},
    'no_weeds':        {'en': 'No weeds detected in this scan.','kn': 'ಈ ಸ್ಕ್ಯಾನ್‌ನಲ್ಲಿ ಕಳೆ ಕಂಡುಬಂದಿಲ್ಲ.','hi': 'इस स्कैन में कोई खरपतवार नहीं मिली।'},
    'weed_count':      {'en': 'Weeds',    'kn': 'ಕಳೆ',    'hi': 'खरपतवार'},
    'confidence':      {'en': 'Confidence','kn': 'ವಿಶ್ವಾಸ', 'hi': 'विश्वास'},
    'severity':        {'en': 'Severity',  'kn': 'ತೀವ್ರತೆ', 'hi': 'गंभीरता'},
    'low':             {'en': 'Low',       'kn': 'ಕಡಿಮೆ',  'hi': 'कम'},
    'moderate':        {'en': 'Moderate',  'kn': 'ಮಧ್ಯಮ',  'hi': 'मध्यम'},
    'high':            {'en': 'High',      'kn': 'ಹೆಚ್ಚು',  'hi': 'अधिक'},
    'herbicide':       {'en': 'Herbicide', 'kn': 'ಸಸ್ಯನಾಶಕ','hi': 'शाकनाशक'},
    'dose':            {'en': 'Dose',      'kn': 'ಡೋಸ್',   'hi': 'खुराक'},
    'type':            {'en': 'Type',      'kn': 'ಪ್ರಕಾರ',  'hi': 'प्रकार'},
    'weed_col':        {'en': 'Weed',      'kn': 'ಕಳೆ',    'hi': 'खरपतवार'},
    'safety_note':     {'en': 'Always wear protective gear. Apply during calm weather. Follow label instructions and local regulations.',
                        'kn': 'ಯಾವಾಗಲೂ ರಕ್ಷಣಾ ಸಾಧನಗಳನ್ನು ಧರಿಸಿ. ಶಾಂತ ವಾತಾವರಣದಲ್ಲಿ ಅನ್ವಯಿಸಿ.',
                        'hi': 'हमेशा सुरक्षात्मक गियर पहनें। शांत मौसम में लगाएं।'},
    'view_field_zones':{'en': 'View Field Zones', 'kn': 'ಹೊಲದ ವಲಯಗಳು ನೋಡಿ', 'hi': 'खेत क्षेत्र देखें'},
    'instances':       {'en': 'instances', 'kn': 'ನಿದರ್ಶನಗಳು', 'hi': 'उदाहरण'},
    'instance':        {'en': 'instance',  'kn': 'ನಿದರ್ಶನ',    'hi': 'उदाहरण'},

    // ── History ──
    'scan_history':    {'en': 'Scan History', 'kn': 'ಸ್ಕ್ಯಾನ್ ಇತಿಹಾಸ', 'hi': 'स्कैन इतिहास'},
    'no_history':      {'en': 'No scan history yet', 'kn': 'ಯಾವುದೇ ಸ್ಕ್ಯಾನ್ ಇತಿಹಾಸವಿಲ್ಲ', 'hi': 'अभी कोई स्कैन इतिहास नहीं'},

    // ── Settings ──
    'settings':        {'en': 'Settings',      'kn': 'ಸೆಟ್ಟಿಂಗ್‌ಗಳು', 'hi': 'सेटिंग्स'},
    'account':         {'en': 'Account',       'kn': 'ಖಾತೆ',           'hi': 'खाता'},
    'profile':         {'en': 'Profile',       'kn': 'ಪ್ರೊಫೈಲ್',       'hi': 'प्रोफ़ाइल'},
    'application':     {'en': 'Application',   'kn': 'ಅಪ್ಲಿಕೇಶನ್',     'hi': 'एप्लिकेशन'},
    'notifications':   {'en': 'Notifications', 'kn': 'ಅಧಿಸೂಚನೆಗಳು',   'hi': 'सूचनाएं'},
    'language':        {'en': 'Language',      'kn': 'ಭಾಷೆ',           'hi': 'भाषा'},
    'dark_mode':       {'en': 'Dark Mode',     'kn': 'ಡಾರ್ಕ್ ಮೋಡ್',   'hi': 'डार्क मोड'},
    'units':           {'en': 'Units',         'kn': 'ಘಟಕಗಳು',         'hi': 'इकाइयाँ'},
    'metric':          {'en': 'Metric',        'kn': 'ಮೆಟ್ರಿಕ್',       'hi': 'मेट्रिक'},
    'imperial':        {'en': 'Imperial',      'kn': 'ಇಂಪೀರಿಯಲ್',     'hi': 'इंपीरियल'},
    'about':           {'en': 'About',         'kn': 'ನಮ್ಮ ಬಗ್ಗೆ',     'hi': 'के बारे में'},
    'privacy_policy':  {'en': 'Privacy Policy','kn': 'ಗೌಪ್ಯತಾ ನೀತಿ', 'hi': 'गोपनीयता नीति'},
    'app_version':     {'en': 'App Version',   'kn': 'ಆ್ಯಪ್ ಆವೃತ್ತಿ', 'hi': 'ऐप संस्करण'},
    'sign_out':        {'en': 'Sign out',      'kn': 'ಸೈನ್ ಔಟ್',      'hi': 'साइन आउट'},
    'sign_out_confirm':{'en': 'Sign out?',     'kn': 'ಸೈನ್ ಔಟ್ ಆಗಬೇಕೇ?','hi': 'साइन आउट करें?'},
    'sign_out_msg':    {'en': 'You will need to sign in again to access your data.',
                        'kn': 'ನಿಮ್ಮ ಡೇಟಾ ಪ್ರವೇಶಿಸಲು ಮತ್ತೆ ಸೈನ್ ಇನ್ ಮಾಡಬೇಕಾಗುತ್ತದೆ.',
                        'hi': 'अपना डेटा एक्सेस करने के लिए आपको फिर से साइन इन करना होगा।'},
    'select_language': {'en': 'Select Language','kn': 'ಭಾಷೆ ಆಯ್ಕೆ ಮಾಡಿ','hi': 'भाषा चुनें'},
    'english':         {'en': 'English',       'kn': 'ಇಂಗ್ಲಿಷ್',      'hi': 'अंग्रेज़ी'},
    'kannada':         {'en': 'Kannada',       'kn': 'ಕನ್ನಡ',          'hi': 'कन्नड़'},
    'hindi':           {'en': 'Hindi',         'kn': 'ಹಿಂದಿ',          'hi': 'हिंदी'},

    // ── Splash ──
    'loading_farm':    {'en': 'Loading your farm…', 'kn': 'ನಿಮ್ಮ ಜಮೀನು ಲೋಡ್ ಆಗುತ್ತಿದೆ…', 'hi': 'आपका खेत लोड हो रहा है…'},
    'login_title':     {'en': 'Sign In',   'kn': 'ಸೈನ್ ಇನ್',  'hi': 'साइन इन करें'},
    // ── Agronomy & Detection Results ──
    'crop_name':       {'en': 'Crop Name',     'kn': 'ಬೆಳೆಯ ಹೆಸರು',    'hi': 'फसल का नाम'},
    'weed_name':       {'en': 'Weed Name',     'kn': 'ಕಳೆಯ ಹೆಸರು',     'hi': 'खरपतवार का नाम'},
    'weed_names_detected': {'en': 'Weed Name(s) Detected', 'kn': 'ಪತ್ತೆಯಾದ ಕಳೆಗಳ ಹೆಸರು', 'hi': 'पहचाने गए खरपतवार'},
    'infestation_level':{'en': 'Infestation Level', 'kn': 'ಕಳೆ ಹರಡುವಿಕೆ ಮಟ್ಟ', 'hi': 'खरपतवार संक्रमण स्तर'},
    'herbicides_name': {'en': 'Herbicides Name', 'kn': 'ಶಿಫಾರಸು ಸಸ್ಯನಾಶಕ ಹೆಸರು', 'hi': 'अनुशंसित शाकनाशक'},
    'buy_herbicide_online': {'en': 'Buy Herbicide Online', 'kn': 'ಸಸ್ಯನಾಶಕವನ್ನು ಆನ್‌ಲೈನ್‌ ಖರೀದಿಸಿ', 'hi': 'ऑनलाइन शाकनाशक खरीदें'},
    'total_weeds_detected': {'en': 'Total Weeds Detected', 'kn': 'ಒಟ್ಟು ಪತ್ತೆಯಾದ ಕಳೆಗಳು', 'hi': 'कुल पहचाने गए खरपतवार'},
    'crop_field_protected': {'en': 'Field Protected', 'kn': 'ರಕ್ಷಿತ ಬೆಳೆ', 'hi': 'संरक्षित फसल'},
    'no_weeds_clean':  {'en': 'No weeds detected - Clean crop', 'kn': 'ಯಾವುದೇ ಕಳೆಗಳಿಲ್ಲ - ಸ್ವಚ್ಛ ಬೆಳೆ', 'hi': 'कोई खरपतवार नहीं - स्वच्छ फसल'},
    'priority_treatment_zone': {'en': 'High Priority Treatment Zone', 'kn': 'ಹೆಚ್ಚಿನ ಆದ್ಯತೆಯ ಚಿಕಿತ್ಸಾ ವಲಯ', 'hi': 'उच्च प्राथमिकता उपचार क्षेत्र'},

    // ── Precision ROI & Savings ──
    'precision_roi_savings': {'en': 'Precision ROI & Savings', 'kn': 'ನಿಖರ ಹೂಡಿಕೆ ಮೌಲ್ಯ & ಉಳಿತಾಯ', 'hi': 'सटीक निवेश लाभ और बचत'},
    'roi_savings_badge':     {'en': 'SAVINGS', 'kn': 'ಉಳಿತಾಯ', 'hi': 'बचत'},
    'roi_saved_per_acre':    {'en': 'saved per acre via Spot Spraying', 'kn': 'ಸ್ಪಾಟ್ ಸಿಂಪರಣೆಯಿಂದ ಪ್ರತಿ ಎಕರೆಗೆ ಉಳಿತಾಯ', 'hi': 'स्पॉट छिड़काव से प्रति एकड़ बचत'},
    'traditional_spray':     {'en': 'Traditional Blanket Spray', 'kn': 'ಸಾಂಪ್ರದಾಯಿಕ ಪೂರ್ಣ ಸಿಂಪರಣೆ', 'hi': 'पारंपरिक पूर्ण छिड़काव'},
    'weedguard_spot_spray':  {'en': 'WeedGuard Spot Spray', 'kn': 'ವೀಡ್‌ಗಾರ್ಡ್ ನಿಖರ ಸ್ಪಾಟ್ ಸಿಂಪರಣೆ', 'hi': 'वीडगार्ड सटीक स्पॉट छिड़काव'},
    'water_saved_label':     {'en': 'water saved', 'kn': 'ನೀರಿನ ಉಳಿತಾಯ', 'hi': 'पानी की बचत'},
    'less_soil_residue':     {'en': '70% less soil chemical residue', 'kn': '೭೦% ಕಡಿಮೆ ಮಣ್ಣಿನ ರಾಸಾಯನಿಕ ಶೇಷ', 'hi': '70% कम रासायनिक अवशेष'},
    'chemical':              {'en': 'chemical', 'kn': 'ರಾಸಾಯನಿಕ', 'hi': 'रसायन'},

    // ── Zero Chemical Bio & Organic Solutions ──
    'zero_chemical_bio':     {'en': 'Zero-Chemical Bio & Organic Solutions', 'kn': 'ರಾಸಾಯನಿಕ ಮುಕ್ತ ಸಾವಯವ & ಜೈವಿಕ ನಿಯಂತ್ರಣ', 'hi': 'शून्य-रासायनिक जैविक एवं प्राकृतिक उपचार'},
    'bio_subtitle':          {'en': 'Eco-friendly alternatives & non-toxic management', 'kn': 'ಪರಿಸರಸ್ನೇಹಿ ಪರ್ಯಾಯಗಳು ಮತ್ತು ನೈಸರ್ಗಿಕ ಕಳೆ ನಿರ್ವಹಣೆ', 'hi': 'पर्यावरण-अनुकूल विकल्प एवं गैर-विषाक्त खरपतवार प्रबंधन'},
    'eco_mode':              {'en': 'ECO MODE', 'kn': 'ಪರಿಸರ ಮೋಡ್', 'hi': 'इको मोड'},
    'natural_bio_herbicide': {'en': 'Natural Contact Bio-Herbicide', 'kn': 'ನೈಸರ್ಗಿಕ ಸಂಪರ್ಕ ಜೈವಿಕ ಸಸ್ಯನಾಶಕ', 'hi': 'प्राकृतिक संपर्क बायो-हर्बिसाइड'},
    'natural_bio_detail':    {'en': 'Mix 1 Litre White Vinegar (20% Acetic Acid) + 100g Rock Salt + 20ml Lemon/Neem Oil. Spray directly on weed leaves during bright sun at noon for instant foliar desiccation.',
                              'kn': '೧ ಲೀಟರ್ ಬಿಳಿ ವಿನೆಗರ್ (೨೦% ಅಸಿಟಿಕ್ ಆಮ್ಲ) + ೧೦೦ ಗ್ರಾಂ ಕಲ್ಲುಪ್ಪು + ೨೦ ಮಿ.ಲೀ ಬೇವಿನ ಎಣ್ಣೆ ಮಿಶ್ರಣ ಮಾಡಿ. ಮಧ್ಯಾಹ್ನದ ಬಿಸಿಲಿನಲ್ಲಿ ಕಳೆ ಎಲೆಗಳ ಮೇಲೆ ನೇರವಾಗಿ ಸಿಂಪಡಿಸಿ.',
                              'hi': '1 लीटर सफेद सिरका + 100 ग्राम सेंधा नमक + 20 मिली नीम का तेल मिलाएं। दोपहर की तेज धूप में खरपतवार की पत्तियों पर सीधे छिड़कें।'},
    'certified_organic':     {'en': 'Certified Organic', 'kn': 'ಪ್ರಮಾಣೀಕೃತ ಸಾವಯವ', 'hi': 'प्रमाणित जैविक'},
    'mechanical_cultivation':{'en': 'Mechanical Inter-Cultivation', 'kn': 'ಯಾಂತ್ರಿಕ ಎಡೆಕುಂಟೆ ಕಳೆ ನಿರ್ವಹಣೆ', 'hi': 'यांत्रिक निराई-गुड़ाई'},
    'mechanical_detail':     {'en': 'Use twin-wheel hand hoe or shallow blade harrow at 15–20 days after crop emergence. Cut weeds at crown level before seed setting to deplete root carbohydrates.',
                              'kn': 'ಬೆಳೆ ಬಂದ ೧೫-೨೦ ದಿನಗಳಲ್ಲಿ ಕೈ ಕುಂಟೆ ಅಥವಾ ವೀಡರ್ ಬಳಸಿ. ಬೀಜ ಕಟ್ಟುವ ಮೊದಲೇ ಕಳೆಗಳ ಬೇರುಗಳನ್ನು ತೆಗೆದುಹಾಕಿ.',
                              'hi': 'फसल उगने के 15-20 दिनों के बाद व्हील हो या वीडर का उपयोग करें। बीज बनने से पहले खरपतवार की जड़ों को नष्ट करें।'},
    'physical_control':      {'en': 'Physical Control', 'kn': 'ಭೌತಿಕ ನಿಯಂತ್ರಣ', 'hi': 'भौतिक नियंत्रण'},
    'bio_mulching':          {'en': 'Bio-Mulching & Shading', 'kn': 'ಜೈವಿಕ ಹೊದಿಕೆ & ಮಣ್ಣು ರಕ್ಷಣೆ (ಮಲ್ಚಿಂಗ್)', 'hi': 'बायो-मल्चिंग एवं छाया'},
    'bio_mulching_detail':   {'en': 'Apply 8–10 cm dry paddy straw or sugarcane trash mulch between crop rows. Prevents sunlight penetration (zero weed germination) and conserves 35% soil moisture.',
                              'kn': 'ಸಾಲುಗಳ ನಡುವೆ ಒಣ ಹುಲ್ಲು ಅಥವಾ ಕಬ್ಬಿನ ರವದಿಯ ೮-೧೦ ಸೆಂ.ಮೀ ಹೊದಿಕೆ ಹಾಕಿ. ಸೂರ್ಯನ ಬೆಳಕು ತಡೆದು ಕಳೆ ಮೊಳಕೆಯಾಗುವುದನ್ನು ನಿಲ್ಲಿಸುತ್ತದೆ ಮತ್ತು ತೇವಾಂಶ ಉಳಿಸುತ್ತದೆ.',
                              'hi': 'फसल की कतारों के बीच 8-10 सेमी सूखी पुआल या पत्तों की मल्चिंग लगाएं। यह धूप रोककर खरपतवार उगने से रोकता है और नमी बनाए रखता है।'},
    'moisture_saver':        {'en': 'Moisture Saver', 'kn': 'ತೇವಾಂಶ ಸಂರಕ್ಷಕ', 'hi': 'नमी संरक्षक'},

    // ── Herbicide Resistance Warning ──
    'herbicide_resistance_warning': {'en': 'Herbicide Resistance Warning', 'kn': 'ಸಸ್ಯನಾಶಕ ನಿರೋಧಕತೆ ಎಚ್ಚರಿಕೆ', 'hi': 'शाकनाशी प्रतिरोधक चेतावनी'},
    'post_spray_tracker':    {'en': 'Post-Spray Mortality Tracker', 'kn': 'ಸಿಂಪರಣೆ ನಂತರದ ಕಳೆ ನಿರ್ಮೂಲನೆ ಟ್ರ್ಯಾಕರ್', 'hi': 'छिड़काव बाद खरपतवार नियंत्रण ट्रैकर'},
    'followup_audit':        {'en': 'Follow-up Efficacy Audit', 'kn': 'ದಕ್ಷತೆ ಪರಿಶೀಲನಾ ಲೆಕ್ಕಪರಿಶೋಧನೆ', 'hi': 'प्रभावशीलता ऑडिट'},
    'eradicated_badge':      {'en': 'ERADICATED', 'kn': 'ನಿರ್ಮೂಲನೆ', 'hi': 'नष्ट'},
    'initial_scan':          {'en': 'Initial Scan', 'kn': 'ಆರಂಭಿಕ ಸ್ಕ್ಯಾನ್', 'hi': 'प्रारंभिक स्कैन'},
    'rescan':                {'en': 'Rescan', 'kn': 'ಮರು ಸ್ಕ್ಯಾನ್', 'hi': 'पुनः स्कैन'},
    'weeds_remaining':       {'en': 'Weeds Remaining', 'kn': 'ಉಳಿದಿರುವ ಕಳೆಗಳು', 'hi': 'शेष खरपतवार'},
    'resistance_alert_msg':  {'en': 'Low weed mortality detected. Weeds may have developed tolerance to the active ingredient. Switch to an alternative Mode of Action (MoA) herbicide group.',
                              'kn': 'ಕಡಿಮೆ ಕಳೆ ನಿರ್ಮೂಲನೆ ಪತ್ತೆಯಾಗಿದೆ! ಕಳೆಗಳು ಈ ರಾಸಾಯನಿಕಕ್ಕೆ ನಿರೋಧಕತೆ ಬೆಳೆಸಿಕೊಂಡಿರಬಹುದು. ಪರ್ಯಾಯ ಸಸ್ಯನಾಶಕ ಗುಂಪನ್ನು (HRAC MoA) ಬಳಸಿ ಅಥವಾ ಯಾಂತ್ರಿಕವಾಗಿ ತೆಗೆಯಿರಿ.',
                              'hi': 'कम खरपतवार नियंत्रण मिला। खरपतवारों में इस रसायन के प्रति सहनशीलता आ सकती है। वैकल्पिक रासायनिक समूह (MoA) अपनाएं।'},
    'efficacy_success_msg':  {'en': 'Excellent treatment efficacy. Weed population has been drastically reduced with healthy crop recovery.',
                              'kn': 'ಉತ್ತಮ ಕಳೆ ನಿಯಂತ್ರಣ ಫಲಿತಾಂಶ. ಕಳೆಗಳು ಗಣನೀಯವಾಗಿ ಕಡಿಮೆಯಾಗಿದ್ದು ಬೆಳೆ ಆರೋಗ್ಯಕರವಾಗಿ ಚೇತರಿಸಿಕೊಳ್ಳುತ್ತಿದೆ.',
                              'hi': 'उत्कृष्ट उपचार परिणाम। खरपतवारों की संख्या बहुत कम हो गई है और फसल स्वस्थ है।'},

    // ── App Usage Manual & Rate App ──
    'app_usage_manual':      {'en': 'App Usage Manual', 'kn': 'ಆ್ಯಪ್ ಬಳಕೆಯ ಕೈಪಿಡಿ', 'hi': 'ऐप उपयोग निर्देशिका'},
    'app_manual_subtitle':   {'en': 'Complete step-by-step user guide for farmers', 'kn': 'ರೈತರಿಗೆ ಆ್ಯಪ್ ಬಳಸುವ ಹಂತ-ಹಂತದ ಸಂಪೂರ್ಣ ಮಾರ್ಗದರ್ಶಿ', 'hi': 'किसानों के लिए चरण-दर-चरण संपूर्ण गाइड'},
    'rate_our_app':          {'en': 'Rate Our App (5 Stars)', 'kn': 'ನಮ್ಮ ಆ್ಯಪ್ ರೇಟ್ ಮಾಡಿ (೫ ಸ್ಟಾರ್)', 'hi': 'हमारे ऐप को 5 स्टार दें'},
    'rate_app_subtitle':     {'en': 'Share your experience with WeedGuard AI', 'kn': 'ವೀಡ್‌ಗಾರ್ಡ್ AI ನೊಂದಿಗೆ ನಿಮ್ಮ ಅನುಭವವನ್ನು ಹಂಚಿಕೊಳ್ಳಿ', 'hi': 'वीडगार्ड AI के साथ अपना अनुभव साझा करें'},
    'feedback_submitted':    {'en': 'Thank you for your rating & feedback!', 'kn': 'ನಿಮ್ಮ ಅಮೂಲ್ಯವಾದ ರೇಟಿಂಗ್ ಮತ್ತು ಪ್ರತಿಕ್ರಿಯೆಗೆ ಧನ್ಯವಾದಗಳು!', 'hi': 'आपकी रेटिंग और समीक्षा के लिए धन्यवाद!'},
    'submit_rating':         {'en': 'Submit Rating', 'kn': 'ರೇಟಿಂಗ್ ಸಲ್ಲಿಸಿ', 'hi': 'रेटिंग सबमिट करें'},
    'weather_spray_advisory': {'en': 'Weather & Spray Advisory', 'kn': 'ಹವಾಮಾನ ಮತ್ತು ಸಿಂಪರಣಾ ಸಲಹೆ', 'hi': 'मौसम एवं छिड़काव परामर्श'},
    'farming_tip':           {'en': 'Farming Tip', 'kn': 'ಕೃಷಿ ಸಲಹೆ', 'hi': 'कृषि सुझाव'},
    'delete_account':        {'en': 'Delete Account', 'kn': 'ಖಾತೆ ಅಳಿಸಿ', 'hi': 'खाता हटाएं'},
    'delete_account_confirm':{'en': 'Are you sure you want to delete your account? All your scans, fields, and profile data will be permanently deleted.',
                              'kn': 'ನಿಮ್ಮ ಖಾತೆಯನ್ನು ಶಾಶ್ವತವಾಗಿ ಅಳಿಸಲು ನೀವು ಖಚಿತವಾಗಿ ಬಯಸುವಿರಾ? ನಿಮ್ಮ ಎಲ್ಲಾ ಸ್ಕ್ಯಾನ್‌ಗಳು, ಹೊಲಗಳು ಮತ್ತು ಪ್ರೊಫೈಲ್ ಡೇಟಾ ಅಳಿಸಿಹೋಗುತ್ತದೆ.',
                              'hi': 'क्या आप वाकई अपना खाता हटाना चाहते हैं? आपके सभी स्कैन, खेत और प्रोफ़ाइल डेटा स्थायी रूप से हटा दिए जाएंगे।'},
    'account_deleted':       {'en': 'Account deleted successfully', 'kn': 'ಖಾತೆಯನ್ನು ಯಶಸ್ವಿಯಾಗಿ ಅಳಿಸಲಾಗಿದೆ', 'hi': 'खाता सफलतापूर्वक हटा दिया गया'},
    'experience_question':   {'en': 'What did you like the most about our app?', 'kn': 'ನಮ್ಮ ಆ್ಯಪ್‌ನಲ್ಲಿ ನಿಮಗೆ ಹೆಚ್ಚು ಇಷ್ಟವಾದದ್ದು ಏನು?', 'hi': 'आपको हमारे ऐप में सबसे अच्छा क्या लगा?'},

    // ── Weather & Temperature ──
    'search_city_hint':        {'en': 'Search city or farm location...', 'kn': 'ನಗರ ಅಥವಾ ಜಮೀನಿನ ಸ್ಥಳ ಹುಡುಕಿ...', 'hi': 'शहर या खेत का स्थान खोजें...'},
    'current_location':        {'en': 'Current Location', 'kn': 'ಪ್ರಸ್ತುತ ಸ್ಥಳ', 'hi': 'वर्तमान स्थान'},
    'feels_like':              {'en': 'Feels like', 'kn': 'ಅನುಭವ', 'hi': 'महसूस'},
    'feels_short':             {'en': 'Feels', 'kn': 'ಅನುಭವ', 'hi': 'महसूस'},
    'humidity':                {'en': 'Humidity', 'kn': 'ಆರ್ದ್ರತೆ', 'hi': 'नमी'},
    'wind_speed':              {'en': 'Wind Speed', 'kn': 'ಗಾಳಿಯ ವೇಗ', 'hi': 'हवा की गति'},
    'pressure':                {'en': 'Pressure', 'kn': 'ಒತ್ತಡ', 'hi': 'दबाव'},
    'rain_risk':               {'en': 'Rain Risk', 'kn': 'ಮಳೆಯ ಅಪಾಯ', 'hi': 'बारिश का जोखिम'},
    'temperature':             {'en': 'Temperature', 'kn': 'ತಾಪಮಾನ', 'hi': 'तापमान'},
    'live':                    {'en': 'Live', 'kn': 'ಲೈವ್', 'hi': 'लाइव'},
    'gps_tooltip':             {'en': 'Detect current location via GPS', 'kn': 'GPS ಮೂಲಕ ಪ್ರಸ್ತುತ ಸ್ಥಳವನ್ನು ಗುರುತಿಸಿ', 'hi': 'GPS द्वारा वर्तमान स्थान का पता लगाएं'},
    'weather_load_error':      {'en': 'Could not load weather data for this location.', 'kn': 'ಈ ಸ್ಥಳದ ಹವಾಮಾನ ಮಾಹಿತಿಯನ್ನು ಲೋಡ್ ಮಾಡಲು ಸಾಧ್ಯವಾಗಲಿಲ್ಲ.', 'hi': 'इस स्थान के लिए मौसम डेटा लोड नहीं किया जा सका।'},
    'location_not_found':      {'en': 'Location not found. Try searching another city or use GPS.', 'kn': 'ಸ್ಥಳ ಕಂಡುಬಂದಿಲ್ಲ. ಮತ್ತೊಂದು ನಗರವನ್ನು ಹುಡುಕಿ ಅಥವಾ GPS ಬಳಸಿ.', 'hi': 'स्थान नहीं मिला। दूसरा शहर खोजें या GPS का उपयोग करें।'},

    // ── Spray Advisory Statuses ──
    'spray_status_do_not':     {'en': 'DO NOT SPRAY', 'kn': 'ಸಿಂಪಡಿಸಬೇಡಿ', 'hi': 'छिड़काव न करें'},
    'spray_status_not_rec':    {'en': 'SPRAYING NOT RECOMMENDED', 'kn': 'ಸಿಂಪರಣೆ ಶಿಫಾರಸು ಮಾಡಲಾಗಿಲ್ಲ', 'hi': 'छिड़काव की सिफारिश नहीं है'},
    'spray_status_poor':       {'en': 'POOR SPRAY CONDITIONS', 'kn': 'ಕಳಪೆ ಸಿಂಪರಣಾ ಪರಿಸ್ಥಿತಿ', 'hi': 'खराब छिड़काव स्थिति'},
    'spray_status_drift':      {'en': 'HIGH DRIFT RISK', 'kn': 'ಹೆಚ್ಚಿನ ಗಾಳಿ ತೇಲುವಿಕೆ ಅಪಾಯ', 'hi': 'अधिक बहाव जोखिम'},
    'spray_status_moderate':   {'en': 'MODERATE CONDITIONS', 'kn': 'ಮಧ್ಯಮ ಸಿಂಪರಣಾ ಪರಿಸ್ಥಿತಿ', 'hi': 'मध्यम छिड़काव स्थिति'},
    'spray_status_excellent':  {'en': 'EXCELLENT TO SPRAY', 'kn': 'ಸಿಂಪರಣೆಗೆ ಅತ್ಯುತ್ತಮ ಸಮಯ', 'hi': 'छिड़काव के लिए उत्तम समय'},

    // ── Spray Advisory Titles ──
    'spray_title_rain':        {'en': 'High Rain Risk — Herbicide Wash-off', 'kn': 'ಹೆಚ್ಚಿನ ಮಳೆ ಅಪಾಯ — ಸಸ್ಯನಾಶಕ ಕೊಚ್ಚಿಹೋಗುವಿಕೆ', 'hi': 'बारिश का भारी जोखिम — दवा बहने का खतरा'},
    'spray_title_high_temp':   {'en': 'High Temperature Alert (>32°C)', 'kn': 'ಹೆಚ್ಚಿನ ತಾಪಮಾನದ ಎಚ್ಚರಿಕೆ (>೩೨°C)', 'hi': 'उच्च तापमान चेतावनी (>32°C)'},
    'spray_title_low_temp':    {'en': 'Low Temperature Alert (<15°C)', 'kn': 'ಕಡಿಮೆ ತಾಪಮಾನದ ಎಚ್ಚರಿಕೆ (<೧೫°C)', 'hi': 'कम तापमान चेतावनी (<15°C)'},
    'spray_title_high_wind':   {'en': 'High Wind Speed', 'kn': 'ಹೆಚ್ಚಿನ ಗಾಳಿಯ ವೇಗ', 'hi': 'हवा की तेज गति'},
    'spray_title_low_humidity':{'en': 'Low Humidity (<40%)', 'kn': 'ಕಡಿಮೆ ಆರ್ದ್ರತೆ (<೪೦%)', 'hi': 'कम नमी (<40%)'},
    'spray_title_optimal':     {'en': 'Ideal Herbicide Application Window', 'kn': 'ಸಸ್ಯನಾಶಕ ಸಿಂಪರಣೆಗೆ ಸೂಕ್ತ ಸಮಯ', 'hi': 'शाकनाशी छिड़काव के लिए आदर्श समय'},

    // ── Spray Advisory Advice ──
    'spray_advice_rain':       {'en': 'Active precipitation will wash away herbicides into runoff. Wait until rainfall stops and foliage dries completely.',
                                'kn': 'ಮಳೆಯು ಸಸ್ಯನಾಶಕವನ್ನು ತೊಳೆದು ವ್ಯರ್ಥ ಮಾಡುತ್ತದೆ. ಮಳೆ ನಿಂತು ಎಲೆಗಳು ಸಂಪೂರ್ಣ ಒಣಗುವವರೆಗೆ ಕಾಯಿರಿ.',
                                'hi': 'बारिश से दवा बहकर नष्ट हो जाएगी। बारिश रुकने और पत्तियों के पूरी तरह सूखने तक प्रतीक्षा करें।'},
    'spray_advice_high_temp':  {'en': 'High temperatures cause rapid herbicide droplet evaporation and severe crop phototoxicity/leaf burn.',
                                'kn': 'ಹೆಚ್ಚಿನ ತಾಪಮಾನದಿಂದ ಹನಿಗಳು ಬೇಗ ಆವಿಯಾಗಿ ಬೆಳೆಯ ಎಲೆಗಳು ಸುಡುವ ಅಪಾಯವಿರುತ್ತದೆ.',
                                'hi': 'उच्च तापमान से दवा तेजी से वाष्पित होती है और फसल की पत्तियां झुलसने का खतरा रहता है।'},
    'spray_advice_low_temp':   {'en': 'Weed metabolism slows significantly in cold temperatures, reducing systemic herbicide absorption.',
                                'kn': 'ಶೀತ ವಾತಾವರಣದಲ್ಲಿ ಕಳೆಗಳ ಚಟುವಟಿಕೆ ನಿಧಾನವಾಗಿದ್ದು, ಸಸ್ಯನಾಶಕ ಹೀರಿಕೊಳ್ಳುವಿಕೆ ಗಣನೀಯವಾಗಿ ಕಡಿಮೆಯಾಗುತ್ತದೆ.',
                                'hi': 'ठंड के मौसम में खरपतवारों की गतिविधि धीमी हो जाती है, जिससे दवा का असर कम होता है।'},
    'spray_advice_high_wind':  {'en': 'Wind exceeding 4.5 m/s causes spray drift onto neighboring sensitive crops and uneven coverage.',
                                'kn': '೪.೫ ಮೀ/ಸೆ ಗಿಂತ ಹೆಚ್ಚಿನ ಗಾಳಿಯು ಪಕ್ಕದ ಬೆಳೆಗಳ ಮೇಲೆ ಔಷಧಿ ತೂರಿಹೋಗಲು ಕಾರಣವಾಗುತ್ತದೆ.',
                                'hi': '4.5 मी/से से अधिक हवा चलने पर दवा उड़कर पड़ोसी फसलों पर गिर सकती है और छिड़काव असमान होता है।'},
    'spray_advice_low_humidity':{'en': 'Low relative humidity accelerates droplet evaporation before weed foliar penetration. Use larger droplet nozzles.',
                                 'kn': 'ಕಡಿಮೆ ಆರ್ದ್ರತೆಯು ಎಲೆಗಳು ಹೀರುವ ಮೊದಲೇ ಹನಿಗಳನ್ನು ಆವಿಯಾಗಿಸುತ್ತದೆ. ದಪ್ಪ ಹನಿ ಬರುವ ನಳಿಕೆ ಬಳಸಿ.',
                                 'hi': 'कम नमी के कारण पत्तियां सोखने से पहले ही बूंदें सूख जाती हैं। मोटे फव्वारे वाले नोजल का प्रयोग करें।'},
    'spray_advice_optimal':    {'en': 'Optimal temperature (18°C–28°C), gentle wind (<3 m/s), and suitable humidity ensure maximum systemic uptake and weed kill.',
                                'kn': 'ಸೂಕ್ತ ತಾಪಮಾನ (೧೮°C–೨೮°C), ಮಂದ ಮಾರುತ (<೩ ಮೀ/ಸೆ) ಮತ್ತು ಉತ್ತಮ ಆರ್ದ್ರತೆಯು ಕಳೆಗಳನ್ನು ಬೇರುಸಹಿತ ನಾಶಪಡಿಸಲು ಸಹಕಾರಿ.',
                                'hi': 'अनुकूल तापमान (18°C–28°C), धीमी हवा (<3 मी/से) और उचित नमी से दवा का अधिकतम असर और खरपतवार नष्ट होते हैं।'},

    // ── Spray Advisory Best Time ──
    'recommended_spray_window':{'en': 'Recommended Spray Window', 'kn': 'ಶಿಫಾರಸು ಮಾಡಿದ ಸಿಂಪರಣಾ ಸಮಯ', 'hi': 'अनुशंसित छिड़काव समय'},
    'spray_time_rain':         {'en': 'Postpone application by 24-48 hours until sunny conditions return.', 'kn': 'ಬಿಸಿಲಿನ ವಾತಾವರಣ ಬರುವವರೆಗೆ ೨೪-೪೮ ಗಂಟೆಗಳ ಕಾಲ ಸಿಂಪರಣೆ ಮುಂದೂಡಿ.', 'hi': 'धूप निकलने तक 24-48 घंटे के लिए छिड़काव टाल दें।'},
    'spray_time_high_temp':    {'en': 'Spray during early morning hours (6:00 AM – 9:00 AM) or evening after 5:30 PM.', 'kn': 'ಮುಂಜಾನೆ (೬:೦೦ – ೯:೦೦) ಅಥವಾ ಸಂಜೆ ೫:೩೦ ರ ನಂತರ ಸಿಂಪಡಿಸಿ.', 'hi': 'सुबह जल्दी (6:00 – 9:00 बजे) या शाम 5:30 के बाद छिड़काव करें।'},
    'spray_time_low_temp':     {'en': 'Wait until mid-morning (10:00 AM – 1:00 PM) when solar warming increases.', 'kn': 'ಬಿಸಿಲು ಹೆಚ್ಚಾಗುವವರೆಗೆ ಮಧ್ಯಾಹ್ನ (೧೦:೦೦ – ೧:೦೦) ವರೆಗೆ ಕಾಯಿರಿ.', 'hi': 'धूप तेज होने पर दोपहर (10:00 – 1:00 बजे) तक प्रतीक्षा करें।'},
    'spray_time_high_wind':    {'en': 'Spray during early morning or late evening when thermal air calm prevails.', 'kn': 'ಗಾಳಿ ಶಾಂತವಾಗಿರುವ ಮುಂಜಾನೆ ಅಥವಾ ಸಂಜೆ ವೇಳೆ ಸಿಂಪಡಿಸಿ.', 'hi': 'सुबह जल्दी या देर शाम जब हवा शांत हो तब छिड़काव करें।'},
    'spray_time_low_humidity': {'en': 'Early morning (6:30 AM – 9:00 AM) when dew and atmospheric moisture are optimal.', 'kn': 'ಇಬ್ಬನಿ ಮತ್ತು ತೇವಾಂಶವಿರುವ ಮುಂಜಾನೆ (೬:೩೦ – ೯:೦೦) ಸಿಂಪಡಿಸಿ.', 'hi': 'सुबह (6:30 – 9:00 बजे) जब ओस और नमी अनुकूल हो तब छिड़काव करें।'},
    'spray_time_optimal':      {'en': 'Active window right now through early evening (until 5:00 PM). Ensure calm breeze.', 'kn': 'ಈಗಿನಿಂದ ಸಂಜೆ ೫:೦೦ ರವರೆಗೆ ಅತ್ಯುತ್ತಮ ಸಮಯ. ಮಂದ ಗಾಳಿಯನ್ನು ಖಚಿತಪಡಿಸಿಕೊಳ್ಳಿ.', 'hi': 'अभी से शाम 5:00 बजे तक सबसे अच्छा समय है। शांत हवा सुनिश्चित करें।'},

    // ── Agronomy Spray Rules ──
    'agronomy_spray_rules':    {'en': 'Agronomy Spray Rules', 'kn': 'ಕೃಷಿ ಸಿಂಪರಣಾ ನಿಯಮಗಳು', 'hi': 'कृषि छिड़काव नियम'},
    'spray_rule_temp_title':   {'en': 'Target Temperature: 18°C – 28°C', 'kn': 'ಸೂಕ್ತ ತಾಪಮಾನ: ೧೮°C – ೨೮°C', 'hi': 'आदर्श तापमान: 18°C – 28°C'},
    'spray_rule_temp_desc':    {'en': 'Herbicide uptake is highest when weed stomata are actively open and plants are unstressed.', 'kn': 'ಕಳೆಗಳ ಎಲೆಗಳ ರಂಧ್ರಗಳು ತೆರೆದಾಗ ಮತ್ತು ಗಿಡಗಳಿಗೆ ಒತ್ತಡವಿಲ್ಲದಿದ್ದಾಗ ಸಸ್ಯನಾಶಕ ಹೀರಿಕೊಳ್ಳುವಿಕೆ ಗರಿಷ್ಠವಾಗಿರುತ್ತದೆ.', 'hi': 'जब खरपतवार की पत्तियां सक्रिय होती हैं तब शाकनाशी का अवशोषण सबसे अधिक होता है।'},
    'spray_rule_wind_title':   {'en': 'Wind Speed Limit: < 4 m/s', 'kn': 'ಗಾಳಿಯ ವೇಗ ಮಿತಿ: < ೪ ಮೀ/ಸೆ', 'hi': 'हवा की गति सीमा: < 4 मी/से'},
    'spray_rule_wind_desc':    {'en': 'Strong wind causes drift onto non-target crops. Never spray in gusty conditions.', 'kn': 'ಬಲವಾದ ಗಾಳಿಯು ಇತರ ಬೆಳೆಗಳ ಮೇಲೆ ಔಷಧಿ ಹಾರಲು ಕಾರಣವಾಗುತ್ತದೆ. ಬಿರುಗಾಳಿಯಲ್ಲಿ ಎಂದಿಗೂ ಸಿಂಪಡಿಸಬೇಡಿ.', 'hi': 'तेज हवा से दवा अन्य फसलों पर उड़ती है। तेज हवा या आंधी में कभी छिड़काव न करें।'},
    'spray_rule_moisture_title':{'en': 'Dew & Foliage Moisture', 'kn': 'ಇಬ್ಬನಿ ಮತ್ತು ಎಲೆಗಳ ತೇವಾಂಶ', 'hi': 'ओस और पत्तियों की नमी'},
    'spray_rule_moisture_desc':{'en': 'Avoid spraying when leaves are drenched in heavy water droplets to prevent formulation runoff.', 'kn': 'ಔಷಧ ಕೊಚ್ಚಿಹೋಗುವುದನ್ನು ತಪ್ಪಿಸಲು ಎಲೆಗಳ ಮೇಲೆ ಅತಿಯಾದ ನೀರಿನ ಹನಿಗಳಿದ್ದಾಗ ಸಿಂಪರಣೆ ತಪ್ಪಿಸಿ.', 'hi': 'दवा को बहने से रोकने के लिए जब पत्तियों पर अत्यधिक ओस की बूंदें हों तब छिड़काव से बचें।'},

    // ── Spray Window Dialog ──
    'spray_dialog_title':      {'en': 'Spray-Window Weather Intelligence', 'kn': 'ಸಿಂಪರಣಾ ಹವಾಮಾನ ಮಾಹಿತಿ', 'hi': 'छिड़काव मौसम सलाह'},
    'spray_dialog_subtitle':   {'en': 'Hyper-local drift & rainfastness advisory', 'kn': 'ಸ್ಥಳೀಯ ಗಾಳಿ ತೇಲುವಿಕೆ ಮತ್ತು ಮಳೆ ರಕ್ಷಣೆ ಸಲಹೆ', 'hi': 'स्थानीय बहाव एवं बारिश सुरक्षा सलाह'},
    'spray_optimal_title':     {'en': 'OPTIMAL SPRAY WINDOW', 'kn': 'ಸಿಂಪರಣೆಗೆ ಸೂಕ್ತ ಸಮಯ', 'hi': 'उत्तम छिड़काव समय'},
    'spray_optimal_desc':      {'en': 'Weather conditions are ideal. Minimal chemical drift risk and high leaf absorption.', 'kn': 'ಹವಾಮಾನ ಪರಿಸ್ಥಿತಿಗಳು ಸೂಕ್ತವಾಗಿವೆ. ಕನಿಷ್ಠ ಗಾಳಿ ಅಪಾಯ ಮತ್ತು ಎಲೆಗಳ ಗರಿಷ್ಠ ಹೀರಿಕೊಳ್ಳುವಿಕೆ.', 'hi': 'मौसम अनुकूल है। कम बहाव जोखिम और पत्तियों द्वारा उच्च अवशोषण।'},
    'spray_caution_title':     {'en': 'MODERATE SPRAY CONDITIONS', 'kn': 'ಮಧ್ಯಮ ಸಿಂಪರಣಾ ಪರಿಸ್ಥಿತಿ', 'hi': 'मध्यम छिड़काव स्थिति'},
    'spray_caution_desc':      {'en': 'Spray with coarse flat-fan nozzles and maintain lower boom height.', 'kn': 'ದಪ್ಪ ಹನಿ ನಳಿಕೆಗಳನ್ನು ಬಳಸಿ ಮತ್ತು ಕಡಿಮೆ ಎತ್ತರದಲ್ಲಿ ಸಿಂಪಡಿಸಿ.', 'hi': 'मोटे नोजल का प्रयोग करें और छिड़काव कम ऊंचाई पर रखें।'},
    'spray_dangerous_title':   {'en': 'DO NOT SPRAY', 'kn': 'ಸಿಂಪಡಿಸಬೇಡಿ', 'hi': 'छिड़काव न करें'},
    'spray_dangerous_desc':    {'en': 'Adverse meteorological conditions. Delay application to prevent crop damage or runoff.', 'kn': 'ಪ್ರತಿಕೂಲ ಹವಾಮಾನ. ಬೆಳೆ ಹಾನಿ ಅಥವಾ ರಾಸಾಯನಿಕ ವ್ಯರ್ಥವಾಗುವುದನ್ನು ತಡೆಯಲು ಸಿಂಪರಣೆ ಮುಂದೂಡಿ.', 'hi': 'प्रतिकूल मौसम। फसल के नुकसान या दवा बहने से बचने के लिए छिड़काव टालें।'},
    'spray_golden_hour':       {'en': 'Today 4:00 PM – 6:30 PM (Golden Spray Hour)', 'kn': 'ಇಂದು ಸಂಜೆ ೪:೦೦ – ೬:೩೦ (ಅತ್ಯುತ್ತಮ ಸಿಂಪರಣಾ ಸಮಯ)', 'hi': 'आज शाम 4:00 – 6:30 बजे (सर्वोत्तम छिड़काव समय)'},
    'set_spray_alert':         {'en': 'Set Spray Window Phone Alert', 'kn': 'ಸಿಂಪರಣಾ ಸಮಯದ ಎಚ್ಚರಿಕೆ ಹೊಂದಿಸಿ', 'hi': 'छिड़काव समय का अलर्ट सेट करें'},
    'spray_reminder_active':   {'en': 'Spray Window Reminder Active', 'kn': 'ಸಿಂಪರಣಾ ಸಮಯದ ಎಚ್ಚರಿಕೆ ಸಕ್ರಿಯವಾಗಿದೆ', 'hi': 'छिड़काव अलर्ट सक्रिय है'},
    'spray_reminder_scheduled':{'en': 'Spray window reminder scheduled & notification sent!', 'kn': 'ಸಿಂಪರಣಾ ಸಮಯದ ಎಚ್ಚರಿಕೆಯನ್ನು ನಿಗದಿಪಡಿಸಲಾಗಿದೆ ಮತ್ತು ಅಧಿಸೂಚನೆ ಕಳುಹಿಸಲಾಗಿದೆ!', 'hi': 'छिड़काव अलर्ट शेड्यूल किया गया और सूचना भेजी गई!'},
  };

  String get(String key) {
    final lang = locale.languageCode;
    return _strings[key]?[lang] ?? _strings[key]?['en'] ?? key;
  }

  // Convenience getters
  String get appName => get('app_name');
  String get tagline => get('tagline');
  String get save => get('save');
  String get cancel => get('cancel');
  String get confirm => get('confirm');
  String get delete => get('delete');
  String get loading => get('loading');
  String get error => get('error');
  String get retry => get('retry');
  String get back => get('back');
  String get done => get('done');
  String get navDashboard => get('nav_dashboard');
  String get navFields => get('nav_fields');
  String get navHistory => get('nav_history');
  String get navSettings => get('nav_settings');
  String get myFields => get('my_fields');
  String get addField => get('add_field');
  String get noFieldsYet => get('no_fields_yet');
  String get noFieldsDesc => get('no_fields_desc');
  String get fieldName => get('field_name');
  String get fieldSize => get('field_size');
  String get cropType => get('crop_type');
  String get scanTitle => get('scan_title');
  String get takePhoto => get('take_photo');
  String get chooseGallery => get('choose_gallery');
  String get analyzing => get('analyzing');
  String get scanAgain => get('scan_again');
  String get analysisResults => get('analysis_results');
  String get cropIdentified => get('crop_identified');
  String get weedsIdentified => get('weeds_identified');
  String get herbicideRec => get('herbicide_rec');
  String get noWeeds => get('no_weeds');
  String get confidence => get('confidence');
  String get severity => get('severity');
  String get low => get('low');
  String get moderate => get('moderate');
  String get high => get('high');
  String get herbicide => get('herbicide');
  String get dose => get('dose');
  String get type => get('type');
  String get weedCol => get('weed_col');
  String get safetyNote => get('safety_note');
  String get viewFieldZones => get('view_field_zones');
  String get scanHistory => get('scan_history');
  String get noHistory => get('no_history');
  String get weatherSprayAdvisory => get('weather_spray_advisory');
  String get farmingTip => get('farming_tip');
  String get deleteAccount => get('delete_account');
  String get deleteAccountConfirm => get('delete_account_confirm');
  String get accountDeleted => get('account_deleted');
  String get settings => get('settings');
  String get account => get('account');
  String get profile => get('profile');
  String get application => get('application');
  String get notifications => get('notifications');
  String get language => get('language');
  String get darkMode => get('dark_mode');
  String get units => get('units');
  String get metric => get('metric');
  String get imperial => get('imperial');
  String get about => get('about');
  String get privacyPolicy => get('privacy_policy');
  String get appVersion => get('app_version');
  String get signOut => get('sign_out');
  String get signOutConfirm => get('sign_out_confirm');
  String get signOutMsg => get('sign_out_msg');
  String get selectLanguage => get('select_language');
  String get english => get('english');
  String get kannada => get('kannada');
  String get hindi => get('hindi');
  String get loadingFarm => get('loading_farm');
  String get loginTitle => get('login_title');
  String get email => get('email');
  String get password => get('password');
  String get totalFields => get('total_fields');
  String get totalScans => get('total_scans');
  String get weedsDetected => get('weeds_detected');
  String get recentScans => get('recent_scans');
  String get scanField => get('scan_field');
  String get viewAll => get('view_all');
  String get noRecentScans => get('no_recent_scans');
  String get fieldInfo => get('field_info');
  String get locationText => get('location');
  String get plantingDetails => get('planting_details');
  String get areaHectares => get('area_hectares');
  String get locationLabel => get('location_label');
  String get plantingDate => get('planting_date');
  String get notesOptional => get('notes_optional');
  String get enterFieldName => get('enter_field_name');
  String get enterArea => get('enter_area');
  String get selectDate => get('select_date');
  String get addNotesHint => get('add_notes_hint');
  String get fieldNameReq => get('field_name_req');
  String get saveField => get('save_field');
  String get saveChanges => get('save_changes');
  String get growBetter => get('grow_better');

  // Weather & Spray getters
  String get searchCityHint => get('search_city_hint');
  String get currentLocation => get('current_location');
  String get feelsLike => get('feels_like');
  String get feelsShort => get('feels_short');
  String get humidity => get('humidity');
  String get windSpeed => get('wind_speed');
  String get pressure => get('pressure');
  String get rainRisk => get('rain_risk');
  String get temperature => get('temperature');
  String get live => get('live');
  String get gpsTooltip => get('gps_tooltip');
  String get weatherLoadError => get('weather_load_error');
  String get locationNotFound => get('location_not_found');
  String get recommendedSprayWindow => get('recommended_spray_window');
  String get agronomySprayRules => get('agronomy_spray_rules');
  String get sprayRuleTempTitle => get('spray_rule_temp_title');
  String get sprayRuleTempDesc => get('spray_rule_temp_desc');
  String get sprayRuleWindTitle => get('spray_rule_wind_title');
  String get sprayRuleWindDesc => get('spray_rule_wind_desc');
  String get sprayRuleMoistureTitle => get('spray_rule_moisture_title');
  String get sprayRuleMoistureDesc => get('spray_rule_moisture_desc');
  String get sprayDialogTitle => get('spray_dialog_title');
  String get sprayDialogSubtitle => get('spray_dialog_subtitle');
  String get sprayOptimalTitle => get('spray_optimal_title');
  String get sprayOptimalDesc => get('spray_optimal_desc');
  String get sprayCautionTitle => get('spray_caution_title');
  String get sprayCautionDesc => get('spray_caution_desc');
  String get sprayDangerousTitle => get('spray_dangerous_title');
  String get sprayDangerousDesc => get('spray_dangerous_desc');
  String get sprayGoldenHour => get('spray_golden_hour');
  String get setSprayAlert => get('set_spray_alert');
  String get sprayReminderActive => get('spray_reminder_active');
  String get sprayReminderScheduled => get('spray_reminder_scheduled');

  String translateWeatherCondition(String? condition) {
    if (condition == null || condition.trim().isEmpty) return '';
    final lang = locale.languageCode;
    if (lang == 'en') return condition;

    final lower = condition.toLowerCase();
    if (lower.contains('clear')) return lang == 'kn' ? 'ಶುಭ್ರ ಆಕಾಶ' : 'साफ़ मौसम';
    if (lower.contains('cloud')) return lang == 'kn' ? 'ಮೋಡ ಕವಿದ' : 'बादल';
    if (lower.contains('rain')) return lang == 'kn' ? 'ಮಳೆ' : 'बारिश';
    if (lower.contains('drizzle')) return lang == 'kn' ? 'ತುಂತುರು ಮಳೆ' : 'हल्की बारिश';
    if (lower.contains('thunderstorm')) return lang == 'kn' ? 'ಗುಡುಗು ಸಹಿತ ಮಳೆ' : 'तूफान';
    if (lower.contains('snow')) return lang == 'kn' ? 'ಹಿಮಪಾತ' : 'बर्फबारी';
    if (lower.contains('mist')) return lang == 'kn' ? 'ಮಂಜು' : 'धुंध';
    if (lower.contains('fog')) return lang == 'kn' ? 'ದಟ್ಟ ಮಂಜು' : 'कोहरा';
    if (lower.contains('haze')) return lang == 'kn' ? 'ಬಿಸಿಲು ಮಂಜು' : 'धुंधला';
    return condition;
  }

  String translateWeatherDescription(String? desc) {
    if (desc == null || desc.trim().isEmpty) return '';
    final lang = locale.languageCode;
    if (lang == 'en') return desc;

    final lower = desc.toLowerCase();
    if (lower.contains('clear sky')) return lang == 'kn' ? 'ಸ್ವಚ್ಛ ನೀಲಾಕಾಶ' : 'साफ़ आसमान';
    if (lower.contains('few clouds')) return lang == 'kn' ? 'ಸ್ವಲ್ಪ ಮೋಡಗಳು' : 'हल्के बादल';
    if (lower.contains('scattered clouds')) return lang == 'kn' ? 'ಚದುರಿದ ಮೋಡಗಳು' : 'बिखरे बादल';
    if (lower.contains('broken clouds')) return lang == 'kn' ? 'ಭಾಗಶಃ ಮೋಡ ಕವಿದ' : 'घने बादल';
    if (lower.contains('overcast clouds') || lower.contains('overcast')) return lang == 'kn' ? 'ಸಂಪೂರ್ಣ ಮೋಡ ಕವಿದ' : 'बादल छाए रहेंगे';
    if (lower.contains('light rain')) return lang == 'kn' ? 'ಹಗುರ ಮಳೆ' : 'हल्की बारिश';
    if (lower.contains('moderate rain')) return lang == 'kn' ? 'ಮಧ್ಯಮ ಮಳೆ' : 'मध्यम बारिश';
    if (lower.contains('heavy intensity rain') || lower.contains('heavy rain')) return lang == 'kn' ? 'ಭಾರೀ ಮಳೆ' : 'तेज बारिश';
    if (lower.contains('very heavy rain')) return lang == 'kn' ? 'ಅತಿ ಭಾರೀ ಮಳೆ' : 'मूसलाधार बारिश';
    if (lower.contains('drizzle')) return lang == 'kn' ? 'ತುಂತುರು ಹನಿಗಳು' : 'बूंदाबांदी';
    if (lower.contains('thunderstorm')) return lang == 'kn' ? 'ಗುಡುಗು ಸಿಡಿಲು ಸಹಿತ ಮಳೆ' : 'आंधी-तूफान';
    if (lower.contains('mist') || lower.contains('fog') || lower.contains('haze')) return lang == 'kn' ? 'ಮಂಜಿನ ವಾತಾವರಣ' : 'कोहरा एवं धुंध';
    return translateWeatherCondition(desc);
  }

  String translateCrop(String? cropName) {
    if (cropName == null || cropName.trim().isEmpty) return cropName ?? '';
    final lang = locale.languageCode;
    if (lang == 'en') return cropName;

    final lower = cropName.toLowerCase();

    // ── 1. Cereals & Millets ──
    if (lower.contains('paddy') || lower.contains('rice') || lower.contains('oryza')) {
      return lang == 'kn' ? 'ಭತ್ತ (Paddy/Rice)' : 'धान / चावल (Paddy)';
    }
    if (lower.contains('wheat') || lower.contains('triticum')) {
      return lang == 'kn' ? 'ಗೋಧಿ (Wheat)' : 'गेहूं (Wheat)';
    }
    if (lower.contains('maize') || lower.contains('corn') || lower.contains('zea')) {
      return lang == 'kn' ? 'ಮೆಕ್ಕೆಜೋಳ (Corn/Maize)' : 'मक्का (Maize)';
    }
    if (lower.contains('ragi') || lower.contains('finger millet') || lower.contains('eleusine coracana')) {
      return lang == 'kn' ? 'ರಾಗಿ (Finger Millet/Ragi)' : 'रागी / मडुआ (Ragi)';
    }
    if (lower.contains('sorghum') || lower.contains('jowar') || lower.contains('bicolor')) {
      return lang == 'kn' ? 'ಜೋಳ (Jowar/Sorghum)' : 'ज्वार (Jowar)';
    }
    if (lower.contains('bajra') || lower.contains('pearl millet') || lower.contains('pennisetum')) {
      return lang == 'kn' ? 'ಸಜ್ಜೆ (Bajra/Pearl Millet)' : 'बाजरा (Bajra)';
    }
    if (lower.contains('foxtail millet') || lower.contains('navane') || lower.contains('setaria italica')) {
      return lang == 'kn' ? 'ನವಣೆ (Foxtail Millet)' : 'कंगनी (Foxtail Millet)';
    }
    if (lower.contains('little millet') || lower.contains('same') || lower.contains('panicum sumatrense')) {
      return lang == 'kn' ? 'ಸಾಮೆ (Little Millet)' : 'कुटकी (Little Millet)';
    }
    if (lower.contains('kodo millet') || lower.contains('haraka') || lower.contains('paspalum scrobiculatum')) {
      return lang == 'kn' ? 'ಹಾರಕ (Kodo Millet)' : 'कोदो (Kodo Millet)';
    }
    if (lower.contains('proso millet') || lower.contains('baragu') || lower.contains('panicum miliaceum')) {
      return lang == 'kn' ? 'ಬರಗು (Proso Millet)' : 'चीना (Proso Millet)';
    }
    if (lower.contains('barnyard millet') || lower.contains('oodalu') || lower.contains('echinochloa frumentacea')) {
      return lang == 'kn' ? 'ಊದಲು (Barnyard Millet)' : 'सांवा / झंगोरा (Barnyard Millet)';
    }
    if (lower.contains('barley') || lower.contains('hordeum')) {
      return lang == 'kn' ? 'ಬಾರ್ಲಿ (Barley)' : 'जौ (Barley)';
    }
    if (lower.contains('oats') || lower.contains('avena')) {
      return lang == 'kn' ? 'ಓಟ್ಸ್ (Oats)' : 'जई (Oats)';
    }
    if (lower.contains('millet')) {
      return lang == 'kn' ? 'ಸಿರಿಧಾನ್ಯ / ರಾಗಿ (Millet)' : 'मोटा अनाज / बाजरा (Millet)';
    }

    // ── 2. Vegetables ──
    if (lower.contains('tomato') || lower.contains('lycopersicum')) {
      return lang == 'kn' ? 'ಟೊಮ್ಯಾಟೊ (Tomato)' : 'टमाटर (Tomato)';
    }
    if (lower.contains('potato') || lower.contains('tuberosum')) {
      return lang == 'kn' ? 'ಆಲೂಗಡ್ಡೆ (Potato)' : 'आलू (Potato)';
    }
    if (lower.contains('onion') || lower.contains('cepa')) {
      return lang == 'kn' ? 'ಈರುಳ್ಳಿ (Onion)' : 'प्याज (Onion)';
    }
    if (lower.contains('garlic') || lower.contains('sativum') && lower.contains('allium')) {
      return lang == 'kn' ? 'ಬೆಳ್ಳುಳ್ಳಿ (Garlic)' : 'लहसुन (Garlic)';
    }
    if (lower.contains('ginger') || lower.contains('zingiber')) {
      return lang == 'kn' ? 'ಶುಂಠಿ (Ginger)' : 'अदरक (Ginger)';
    }
    if (lower.contains('turmeric') || lower.contains('curcuma')) {
      return lang == 'kn' ? 'ಅರಿಶಿನ (Turmeric)' : 'हल्दी (Turmeric)';
    }
    if (lower.contains('chilli') || lower.contains('chili') || lower.contains('capsicum') || lower.contains('mirchi')) {
      return lang == 'kn' ? 'ಮೆಣಸಿನಕಾಯಿ (Chilli)' : 'मिर्च (Chilli)';
    }
    if (lower.contains('brinjal') || lower.contains('eggplant') || lower.contains('aubergine') || lower.contains('baingan') || lower.contains('melongena')) {
      return lang == 'kn' ? 'ಬದನೆಕಾಯಿ (Brinjal/Eggplant)' : 'बैंगन (Brinjal)';
    }
    if (lower.contains('okra') || lower.contains('bhendi') || lower.contains('bhindi') || lower.contains('ladies finger') || lower.contains('esculentus')) {
      return lang == 'kn' ? 'ಬೆಂಡೆಕಾಯಿ (Okra/Bhendi)' : 'भिंडी (Okra)';
    }
    if (lower.contains('cabbage') || lower.contains('capitata')) {
      return lang == 'kn' ? 'ಎಲೆಕೋಸು (Cabbage)' : 'पत्ता गोभी (Cabbage)';
    }
    if (lower.contains('cauliflower') || lower.contains('botrytis')) {
      return lang == 'kn' ? 'ಹೂಕೋಸು (Cauliflower)' : 'फूलगोभी (Cauliflower)';
    }
    if (lower.contains('carrot') || lower.contains('carota')) {
      return lang == 'kn' ? 'ಕ್ಯಾರೆಟ್ (Carrot)' : 'गाजर (Carrot)';
    }
    if (lower.contains('radish') || lower.contains('raphanus') || lower.contains('mooli')) {
      return lang == 'kn' ? 'ಮೂಲಂಗಿ (Radish)' : 'मूली (Radish)';
    }
    if (lower.contains('beetroot') || lower.contains('beta vulgaris')) {
      return lang == 'kn' ? 'ಬೀಟ್‌ರೂಟ್ (Beetroot)' : 'चुकंदर (Beetroot)';
    }
    if (lower.contains('cucumber') || lower.contains('cucumis sativus')) {
      return lang == 'kn' ? 'ಸೌತೆಕಾಯಿ (Cucumber)' : 'खीरा (Cucumber)';
    }
    if (lower.contains('bitter gourd') || lower.contains('karela') || lower.contains('charantia')) {
      return lang == 'kn' ? 'ಹಾಗಲಕಾಯಿ (Bitter Gourd)' : 'करेला (Bitter Gourd)';
    }
    if (lower.contains('bottle gourd') || lower.contains('lauki') || lower.contains('siceraria')) {
      return lang == 'kn' ? 'ಸೋರೆಕಾಯಿ (Bottle Gourd)' : 'लौकी (Bottle Gourd)';
    }
    if (lower.contains('ridge gourd') || lower.contains('turai') || lower.contains('acutangula')) {
      return lang == 'kn' ? 'ಹೀರೆಕಾಯಿ (Ridge Gourd)' : 'तोरई (Ridge Gourd)';
    }
    if (lower.contains('snake gourd') || lower.contains('cucumerina')) {
      return lang == 'kn' ? 'ಪಡವಲಕಾಯಿ (Snake Gourd)' : 'चिचिंडा (Snake Gourd)';
    }
    if (lower.contains('ash gourd') || lower.contains('winter melon') || lower.contains('hispida')) {
      return lang == 'kn' ? 'ಬೂದುಗುಂಬಳಕಾಯಿ (Ash Gourd)' : 'पेठा (Ash Gourd)';
    }
    if (lower.contains('pumpkin') || lower.contains('cucurbita') || lower.contains('kaddu')) {
      return lang == 'kn' ? 'ಕುಂಬಳಕಾಯಿ (Pumpkin)' : 'कद्दू (Pumpkin)';
    }
    if (lower.contains('drumstick') || lower.contains('moringa')) {
      return lang == 'kn' ? 'ನುಗ್ಗೆಕಾಯಿ (Drumstick/Moringa)' : 'सहजन / मोरिंगा (Drumstick)';
    }
    if (lower.contains('spinach') || lower.contains('palak') || lower.contains('spinacia')) {
      return lang == 'kn' ? 'ಪಾಲಕ್ ಸೊಪ್ಪು (Spinach)' : 'पालक (Spinach)';
    }
    if (lower.contains('fenugreek') || lower.contains('methi') || lower.contains('trigonella')) {
      return lang == 'kn' ? 'ಮೆಂತೆ ಸೊಪ್ಪು (Fenugreek/Methi)' : 'मेथी (Fenugreek)';
    }
    if (lower.contains('coriander') || lower.contains('cilantro') || lower.contains('coriandrum') || lower.contains('dhania')) {
      return lang == 'kn' ? 'ಕೊತ್ತಂಬರಿ (Coriander)' : 'धनिया (Coriander)';
    }
    if (lower.contains('mint') || lower.contains('pudina') || lower.contains('mentha')) {
      return lang == 'kn' ? 'ಪುದೀನ (Mint)' : 'पुदीना (Mint)';
    }
    if (lower.contains('curry leaf') || lower.contains('curry leaves') || lower.contains('koenigii')) {
      return lang == 'kn' ? 'ಕರಿಬೇವು (Curry Leaves)' : 'कढ़ी पत्ता (Curry Leaves)';
    }
    if (lower.contains('sweet potato') || lower.contains('batatas')) {
      return lang == 'kn' ? 'ಗೆಣಸು (Sweet Potato)' : 'शकरकंद (Sweet Potato)';
    }
    if (lower.contains('tapioca') || lower.contains('cassava') || lower.contains('manihot')) {
      return lang == 'kn' ? 'ಮರಗೆಣಸು (Tapioca/Cassava)' : 'कसावा (Tapioca)';
    }
    if (lower.contains('peas') || lower.contains('pea') || lower.contains('pisum') || lower.contains('matar')) {
      return lang == 'kn' ? 'ಬಟಾಣಿ (Green Peas)' : 'मटर (Green Peas)';
    }
    if (lower.contains('french bean') || lower.contains('beans') || lower.contains('phaseolus')) {
      return lang == 'kn' ? 'ಹುರುಳಿಕಾಯಿ / ಬೀನ್ಸ್ (Beans)' : 'बीन्स / फलियां (Beans)';
    }

    // ── 3. Pulses & Legumes ──
    if (lower.contains('soybean') || lower.contains('soya') || lower.contains('glycine')) {
      return lang == 'kn' ? 'ಸೋಯಾಬೀನ್ (Soybean)' : 'सोयाबीन (Soybean)';
    }
    if (lower.contains('groundnut') || lower.contains('peanut') || lower.contains('arachis')) {
      return lang == 'kn' ? 'ಕಡಲೆಕಾಯಿ (Groundnut)' : 'मूंगफली (Groundnut)';
    }
    if (lower.contains('bengal gram') || lower.contains('chickpea') || lower.contains('chana') || lower.contains('cicer')) {
      return lang == 'kn' ? 'ಕಡಲೆ (Bengal Gram/Chickpea)' : 'चना / छोले (Chickpea)';
    }
    if (lower.contains('red gram') || lower.contains('pigeon pea') || lower.contains('tur') || lower.contains('toor') || lower.contains('arhar') || lower.contains('cajanus')) {
      return lang == 'kn' ? 'ತೊಗರಿ (Red Gram/Toor)' : 'अरहर / तुअर (Pigeon Pea)';
    }
    if (lower.contains('green gram') || lower.contains('moong') || lower.contains('mung') || lower.contains('radiata')) {
      return lang == 'kn' ? 'ಹೆಸರುಕಾಳು (Green Gram/Moong)' : 'मूंग (Green Gram)';
    }
    if (lower.contains('black gram') || lower.contains('urad') || lower.contains('mungo')) {
      return lang == 'kn' ? 'ಉದ್ದಿನಕಾಳು (Black Gram/Urad)' : 'उड़द (Black Gram)';
    }
    if (lower.contains('cowpea') || lower.contains('lobia') || lower.contains('alasande') || lower.contains('unguiculata')) {
      return lang == 'kn' ? 'ಅಲಸಂದೆ (Cowpea)' : 'लोबिया (Cowpea)';
    }
    if (lower.contains('horse gram') || lower.contains('hurali') || lower.contains('kulthi') || lower.contains('uniflorum')) {
      return lang == 'kn' ? 'ಹುರುಳಿ (Horse Gram)' : 'कुलथी (Horse Gram)';
    }
    if (lower.contains('lentil') || lower.contains('masoor') || lower.contains('culinaris')) {
      return lang == 'kn' ? 'ಮಸೂರ (Lentil/Masoor)' : 'मसूर (Lentil)';
    }

    // ── 4. Cash, Commercial & Plantation Crops ──
    if (lower.contains('cotton') || lower.contains('gossypium')) {
      return lang == 'kn' ? 'ಹತ್ತಿ (Cotton)' : 'कपास (Cotton)';
    }
    if (lower.contains('sugarcane') || lower.contains('saccharum')) {
      return lang == 'kn' ? 'ಕಬ್ಬು (Sugarcane)' : 'गन्ना (Sugarcane)';
    }
    if (lower.contains('tobacco') || lower.contains('nicotiana')) {
      return lang == 'kn' ? 'ತಂಬಾಕು / ಹೊಗೆಸೊಪ್ಪು (Tobacco)' : 'तंबाकू (Tobacco)';
    }
    if (lower.contains('rubber') || lower.contains('hevea')) {
      return lang == 'kn' ? 'ರಬ್ಬರ್ (Rubber)' : 'रबर (Rubber)';
    }
    if (lower.contains('coffee') || lower.contains('coffea')) {
      return lang == 'kn' ? 'ಕಾಫಿ (Coffee)' : 'कॉफ़ी (Coffee)';
    }
    if (lower.contains('tea') || lower.contains('camellia')) {
      return lang == 'kn' ? 'ಚಹಾ / ಟೀ (Tea)' : 'चाय (Tea)';
    }
    if (lower.contains('arecanut') || lower.contains('areca') || lower.contains('betel nut') || lower.contains('supari') || lower.contains('catechu')) {
      return lang == 'kn' ? 'ಅಡಿಕೆ (Arecanut)' : 'सुपारी (Areca Nut)';
    }
    if (lower.contains('coconut') || lower.contains('cocos')) {
      return lang == 'kn' ? 'ತೆಂಗಿನಕಾಯಿ / ತೆಂಗು (Coconut)' : 'नारियल (Coconut)';
    }
    if (lower.contains('cardamom') || lower.contains('elettaria')) {
      return lang == 'kn' ? 'ಏಲಕ್ಕಿ (Cardamom)' : 'इलायची (Cardamom)';
    }
    if (lower.contains('black pepper') || lower.contains('pepper') && lower.contains('piper')) {
      return lang == 'kn' ? 'ಕರಿಮೆಣಸು (Black Pepper)' : 'काली मिर्च (Black Pepper)';
    }
    if (lower.contains('betel leaf') || lower.contains('paan') || lower.contains('piper betle')) {
      return lang == 'kn' ? 'ವೀಳ್ಯದೆಲೆ (Betel Leaf)' : 'पान का पत्ता (Betel Leaf)';
    }
    if (lower.contains('cashew') || lower.contains('anacardium')) {
      return lang == 'kn' ? 'ಗೋಡಂಬಿ (Cashew)' : 'काजू (Cashew)';
    }
    if (lower.contains('mulberry') || lower.contains('morus')) {
      return lang == 'kn' ? 'ಹಿಪ್ಪುನೇರಳೆ (Mulberry)' : 'शहतूत (Mulberry)';
    }
    if (lower.contains('jute') || lower.contains('corchorus')) {
      return lang == 'kn' ? 'ಸೆಣಬು (Jute)' : 'जूट / पटसन (Jute)';
    }

    // ── 5. Oilseeds ──
    if (lower.contains('sunflower') || lower.contains('helianthus')) {
      return lang == 'kn' ? 'ಸೂರ್ಯಕಾಂತಿ (Sunflower)' : 'सूरजमुखी (Sunflower)';
    }
    if (lower.contains('mustard') || lower.contains('rapeseed') || lower.contains('canola') || lower.contains('brassica')) {
      return lang == 'kn' ? 'ಸಾಸಿವೆ (Mustard)' : 'सरसों (Mustard)';
    }
    if (lower.contains('sesame') || lower.contains('til') || lower.contains('sesamum')) {
      return lang == 'kn' ? 'ಎಳ್ಳು (Sesame)' : 'तिल (Sesame)';
    }
    if (lower.contains('castor') || lower.contains('ricinus')) {
      return lang == 'kn' ? 'ಹರಳು (Castor)' : 'अरंडी (Castor)';
    }
    if (lower.contains('safflower') || lower.contains('kusube') || lower.contains('carthamus')) {
      return lang == 'kn' ? 'ಕುಸುಬೆ (Safflower)' : 'कुसुम (Safflower)';
    }
    if (lower.contains('flax') || lower.contains('linseed') || lower.contains('usitatissimum')) {
      return lang == 'kn' ? 'ಅಗಸೆ (Flaxseed/Linseed)' : 'अलसी (Flaxseed)';
    }

    // ── 6. Fruits ──
    if (lower.contains('banana') || lower.contains('plantain') || lower.contains('musa')) {
      return lang == 'kn' ? 'ಬಾಳೆ (Banana)' : 'केला (Banana)';
    }
    if (lower.contains('mango') || lower.contains('mangifera')) {
      return lang == 'kn' ? 'ಮಾವು (Mango)' : 'आम (Mango)';
    }
    if (lower.contains('papaya') || lower.contains('carica')) {
      return lang == 'kn' ? 'ಪಪ್ಪಾಯಿ (Papaya)' : 'पपीता (Papaya)';
    }
    if (lower.contains('pomegranate') || lower.contains('punica') || lower.contains('anar')) {
      return lang == 'kn' ? 'ದಾಳಿಂಬೆ (Pomegranate)' : 'अनार (Pomegranate)';
    }
    if (lower.contains('guava') || lower.contains('psidium')) {
      return lang == 'kn' ? 'ಸೀಬೆಹಣ್ಣು / ಪೇರಲ (Guava)' : 'अमरूद (Guava)';
    }
    if (lower.contains('lemon') || lower.contains('lime') || lower.contains('citrus')) {
      return lang == 'kn' ? 'ನಿಂಬೆ (Lemon/Citrus)' : 'नींबू (Lemon)';
    }
    if (lower.contains('orange') || lower.contains('mosambi') || lower.contains('sweet lime')) {
      return lang == 'kn' ? 'ಕಿತ್ತಳೆ / ಮೋಸಂಬಿ (Orange)' : 'संतरा / मौसमी (Orange)';
    }
    if (lower.contains('grape') || lower.contains('vitis')) {
      return lang == 'kn' ? 'ದ್ರಾಕ್ಷಿ (Grapes)' : 'अंगूर (Grapes)';
    }
    if (lower.contains('watermelon') || lower.contains('lanatus')) {
      return lang == 'kn' ? 'ಕಲ್ಲಂಗಡಿ (Watermelon)' : 'तरबूज (Watermelon)';
    }
    if (lower.contains('muskmelon') || lower.contains('cantaloupe')) {
      return lang == 'kn' ? 'ಕರಬೂಜ (Muskmelon)' : 'खरबूजा (Muskmelon)';
    }
    if (lower.contains('apple') || lower.contains('malus')) {
      return lang == 'kn' ? 'ಸೇಬು (Apple)' : 'सेब (Apple)';
    }
    if (lower.contains('sapota') || lower.contains('chiku')) {
      return lang == 'kn' ? 'ಸಪೋಟ / ಚಿಕ್ಕು (Sapota)' : 'चीकू (Sapota)';
    }
    if (lower.contains('jackfruit') || lower.contains('heterophyllus')) {
      return lang == 'kn' ? 'ಹಲಸು (Jackfruit)' : 'कटहल (Jackfruit)';
    }
    if (lower.contains('custard apple') || lower.contains('seetaphal')) {
      return lang == 'kn' ? 'ಸೀತಾಫಲ (Custard Apple)' : 'सीताफल (Custard Apple)';
    }
    if (lower.contains('pineapple') || lower.contains('ananas')) {
      return lang == 'kn' ? 'ಅನಾನಸ್ (Pineapple)' : 'अनानास (Pineapple)';
    }

    // ── 7. Generic Field Crop / Vegetation Fallbacks ──
    if (lower.contains('field crop') || lower.contains('agricultural') || lower.contains('crop field') || lower.contains('cultivation') || lower.contains('crop') || lower.contains('plant') || lower.contains('vegetation')) {
      return lang == 'kn' ? 'ಕೃಷಿ ಹೊಲದ ಬೆಳೆ (Field Crop)' : 'कृषि खेत की फसल (Field Crop)';
    }

    // Smart fallback: clean up botanical annotations and prefix with native crop label
    final cleanCrop = cropName.split('(').first.trim();
    if (cleanCrop.isNotEmpty) {
      return lang == 'kn' ? 'ಕೃಷಿ ಬೆಳೆ: $cleanCrop' : 'फसल: $cleanCrop';
    }

    return cropName;
  }

  String translateWeed(String weedName) {
    if (weedName.trim().isEmpty) return weedName;
    final lang = locale.languageCode;
    if (lang == 'en') return weedName;

    final lower = weedName.toLowerCase();
    if (lower.contains('amaranthus') || lower.contains('pigweed') || lower.contains('chaulai') || lower.contains('amaranth') || lower.contains('viridis')) {
      return lang == 'kn' ? 'ದಂಟು / ಕಳೆ ಹರಿವೆ (Amaranthus/Pigweed)' : 'चौलाई / अमरंथस (Amaranthus)';
    }
    if (lower.contains('cyperus') || lower.contains('nutgrass') || lower.contains('sedge') || lower.contains('motha') || lower.contains('nutsedge') || lower.contains('rotundus')) {
      return lang == 'kn' ? 'ಭದ್ರಮುಷ್ಟಿ / ಜೇಕು (Nutgrass/Cyperus)' : 'मोथा / साइपरस (Nutgrass)';
    }
    if (lower.contains('parthenium') || lower.contains('congress') || lower.contains('carrot grass') || lower.contains('gajjar') || lower.contains('hysterophorus')) {
      return lang == 'kn' ? 'ಕಾಂಗ್ರೆಸ್ ಹುಲ್ಲು / ಪಾರ್ಥೇನಿಯಂ (Parthenium)' : 'गाजर घास / पार्थेनियम (Parthenium)';
    }
    if (lower.contains('echinochloa') || lower.contains('barnyard') || lower.contains('jungle rice') || lower.contains('shama') || lower.contains('crus-galli')) {
      return lang == 'kn' ? 'ಕಾಡು ಭತ್ತ / ಜಾವಡೆ ಹುಲ್ಲು (Barnyard Grass)' : 'सांवा घास (Barnyard Grass)';
    }
    if (lower.contains('cynodon') || lower.contains('bermuda') || lower.contains('hariali') || lower.contains('dub') || lower.contains('doob') || lower.contains('dactylon')) {
      return lang == 'kn' ? 'ಗರಿಕೆ ಹುಲ್ಲು (Bermuda Grass)' : 'दूब घास (Bermuda Grass)';
    }
    if (lower.contains('digitaria') || lower.contains('crabgrass') || lower.contains('sanguinalis')) {
      return lang == 'kn' ? 'ಏಡಿ ಹುಲ್ಲು (Crabgrass)' : 'केकड़ा घास / क्रेबग्रास (Crabgrass)';
    }
    if (lower.contains('convolvulus') || lower.contains('bindweed') || lower.contains('hiran') || lower.contains('arvensis')) {
      return lang == 'kn' ? 'ಬಳ್ಳಿ ಕಳೆ (Field Bindweed)' : 'हिरनखुरी (Field Bindweed)';
    }
    if (lower.contains('chenopodium') || lower.contains('bathua') || lower.contains('lambsquarters') || lower.contains('lambs') || lower.contains('album')) {
      return lang == 'kn' ? 'ಬಾತುವಾ / ಕಾಡು ಪಾಲಕ್ (Bathua)' : 'बथुआ (Bathua/Lambsquarters)';
    }
    if (lower.contains('solanum nigrum') || lower.contains('nightshade') || lower.contains('makoi')) {
      return lang == 'kn' ? 'ಕಾಡು ಕಾಗೆಹಣ್ಣು (Black Nightshade)' : 'मकोय (Black Nightshade)';
    }
    if (lower.contains('eleusine indica') || lower.contains('goosegrass')) {
      return lang == 'kn' ? 'ರಾಗಿ ಹುಲ್ಲು (Goosegrass)' : 'कोदो घास / गूजग्रास (Goosegrass)';
    }
    if (lower.contains('portulaca') || lower.contains('purslane') || lower.contains('kulfa') || lower.contains('oleracea')) {
      return lang == 'kn' ? 'ಗೋಳಿ ಸೊಪ್ಪು (Purslane)' : 'कुलफा / लोनी (Purslane)';
    }
    if (lower.contains('oxalis') || lower.contains('woodsorrel') || lower.contains('wood sorrel') || lower.contains('corniculata')) {
      return lang == 'kn' ? 'ಹುಳಿ ಸೊಪ್ಪು (Wood Sorrel)' : 'खट्टी मीठी बूटी (Oxalis)';
    }
    if (lower.contains('lantana') || lower.contains('camara')) {
      return lang == 'kn' ? 'ಲಂಟಾನ / ರೋಣದ ಗಿಡ (Lantana)' : 'रायमुनिया / लेंटाना (Lantana)';
    }
    if (lower.contains('commelina') || lower.contains('dayflower') || lower.contains('kankawa') || lower.contains('benghalensis')) {
      return lang == 'kn' ? 'ಕನ್ನಡಿ ಸೊಪ್ಪು (Dayflower)' : 'कनवा / कनकौआ (Commelina)';
    }
    if (lower.contains('argemone') || lower.contains('prickly poppy') || lower.contains('mexicana') || lower.contains('satyanashi')) {
      return lang == 'kn' ? 'ಸತ್ಯನಾಶಿ ಮುಳ್ಳು ಕಳೆ (Prickly Poppy)' : 'सत्यानाशी (Argemone)';
    }
    if (lower.contains('trianthema') || lower.contains('horse purslane') || lower.contains('itsit') || lower.contains('portulacastrum')) {
      return lang == 'kn' ? 'ಕೊಮ್ಮೇ ಸೊಪ್ಪು (Horse Purslane)' : 'इटसिट / सांथी (Trianthema)';
    }
    if (lower.contains('eichhornia') || lower.contains('water hyacinth') || lower.contains('crassipes')) {
      return lang == 'kn' ? 'ಜಲಕಳೆ (Water Hyacinth)' : 'जलकुंभी (Water Hyacinth)';
    }
    if (lower.contains('striga') || lower.contains('witchweed') || lower.contains('asiatica')) {
      return lang == 'kn' ? 'ಬೆಂಕಿ ಹುಲ್ಲು (Witchweed)' : 'स्ट्रिगा / आगिया (Witchweed)';
    }
    if (lower.contains('orobanche') || lower.contains('broomrape')) {
      return lang == 'kn' ? 'ತಂಬಾಕು ಮುಳ್ಳು ಕಳೆ (Broomrape)' : 'ओरोबैंकी (Broomrape)';
    }
    if (lower.contains('cuscuta') || lower.contains('dodder') || lower.contains('amarbel')) {
      return lang == 'kn' ? 'ಬಂಗಾರದ ಬಳ್ಳಿ (Dodder)' : 'अमरबेल (Cuscuta)';
    }
    if (lower.contains('dactyloctenium') || lower.contains('crowfoot') || lower.contains('aegyptium')) {
      return lang == 'kn' ? 'ಕಾಗೆಕಾಲು ಹುಲ್ಲು (Crowfoot Grass)' : 'मकर घास (Crowfoot Grass)';
    }
    if (lower.contains('phalaris') || lower.contains('canary grass') || lower.contains('gulli danda') || lower.contains('minor')) {
      return lang == 'kn' ? 'ಗೋಧಿ ಕಳೆ ಹುಲ್ಲು (Canary Grass)' : 'गुल्ली डंडा (Phalaris)';
    }
    if (lower.contains('avena fatua') || lower.contains('wild oat') || lower.contains('jangli jai')) {
      return lang == 'kn' ? 'ಕಾಡು ಜವಾರಿ (Wild Oat)' : 'जंगली जई (Wild Oat)';
    }
    if (lower.contains('ageratum') || lower.contains('billygoat') || lower.contains('conyzoides')) {
      return lang == 'kn' ? 'ವಾಸನೆ ಕಳೆ (Billygoat Weed)' : 'जंगली पुदीना (Ageratum)';
    }
    if (lower.contains('mimosa') || lower.contains('pudica') || lower.contains('touch-me-not')) {
      return lang == 'kn' ? 'ಮುಟ್ಟಿದರೆ ಮುನಿ (Touch-me-not)' : 'छुईमुई (Mimosa)';
    }
    if (lower.contains('euphorbia') || lower.contains('spurge') || lower.contains('hirta') || lower.contains('dudhi')) {
      return lang == 'kn' ? 'ಹಾಲು ಕಳೆ (Spurge)' : 'दूधी घास (Euphorbia)';
    }
    if (lower.contains('setaria') || lower.contains('foxtail')) {
      return lang == 'kn' ? 'ನರಿ ಬಾಲದ ಹುಲ್ಲು (Foxtail)' : 'लोमड़ घास (Foxtail)';
    }
    if (lower.contains('xanthium') || lower.contains('cocklebur') || lower.contains('strumarium')) {
      return lang == 'kn' ? 'ಮುಳ್ಳು ಕಳೆ (Cocklebur)' : 'छोटा धतूरा / घाघरा (Xanthium)';
    }
    if (lower.contains('physalis') || lower.contains('groundcherry')) {
      return lang == 'kn' ? 'ಕಾಡು ಬೋಡೆ ಹಣ್ಣು (Groundcherry)' : 'जंगली रसभरी (Physalis)';
    }
    if (lower.contains('weed') || lower.contains('invasive') || lower.contains('wild plant')) {
      return lang == 'kn' ? 'ಅನಗತ್ಯ ಕಳೆ (Weed)' : 'अवांछित खरपतवार (Weed)';
    }

    final cleanWeed = weedName.split('(').first.trim();
    if (cleanWeed.isNotEmpty) {
      return lang == 'kn' ? 'ಕಳೆ: $cleanWeed' : 'खरपतवार: $cleanWeed';
    }

    return weedName;
  }
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      ['en', 'kn', 'hi'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async => AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
