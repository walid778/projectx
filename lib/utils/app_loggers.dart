
import 'package:logging/logging.dart';

class AppLoggers {
  AppLoggers._();

  static final Logger licenseScreen = Logger('LicenseScreen');
  static final Logger homeScreen = Logger('HomeScreen');
  static final Logger licenseTool = Logger('LicenseTool');

  static final Logger capabilityService =
      Logger('CapabilityService');

  static final Logger database = Logger('Database');

  static final Logger ocrService = Logger('OCRService');

  static final Logger imageService = Logger('ImageService');

  static final Logger app = Logger('App');
}
