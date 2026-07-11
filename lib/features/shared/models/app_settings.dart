class AppSettings {
  const AppSettings({
    required this.onboardingComplete,
    required this.darkMode,
    required this.languageCode,
    required this.addCurrentDate,
    required this.dateFormat,
    required this.dateFontSize,
    required this.dateColorValue,
  });

  factory AppSettings.defaults() {
    return const AppSettings(
      onboardingComplete: false,
      darkMode: false,
      languageCode: 'en',
      addCurrentDate: true,
      dateFormat: 'DD/MM/YYYY',
      dateFontSize: 13,
      dateColorValue: 0xFF2D3748,
    );
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      onboardingComplete: json['onboardingComplete'] as bool? ?? false,
      darkMode: json['darkMode'] as bool? ?? false,
      languageCode: json['languageCode'] as String? ?? 'en',
      addCurrentDate: json['addCurrentDate'] as bool? ?? true,
      dateFormat: json['dateFormat'] as String? ?? 'DD/MM/YYYY',
      dateFontSize: (json['dateFontSize'] as num?)?.toDouble() ?? 13,
      dateColorValue: json['dateColorValue'] as int? ?? 0xFF2D3748,
    );
  }

  final bool onboardingComplete;
  final bool darkMode;
  final String languageCode;
  final bool addCurrentDate;
  final String dateFormat;
  final double dateFontSize;
  final int dateColorValue;

  Map<String, dynamic> toJson() {
    return {
      'onboardingComplete': onboardingComplete,
      'darkMode': darkMode,
      'languageCode': languageCode,
      'addCurrentDate': addCurrentDate,
      'dateFormat': dateFormat,
      'dateFontSize': dateFontSize,
      'dateColorValue': dateColorValue,
    };
  }

  AppSettings copyWith({
    bool? onboardingComplete,
    bool? darkMode,
    String? languageCode,
    bool? addCurrentDate,
    String? dateFormat,
    double? dateFontSize,
    int? dateColorValue,
  }) {
    return AppSettings(
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      darkMode: darkMode ?? this.darkMode,
      languageCode: languageCode ?? this.languageCode,
      addCurrentDate: addCurrentDate ?? this.addCurrentDate,
      dateFormat: dateFormat ?? this.dateFormat,
      dateFontSize: dateFontSize ?? this.dateFontSize,
      dateColorValue: dateColorValue ?? this.dateColorValue,
    );
  }
}
