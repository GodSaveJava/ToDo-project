import 'package:flutter/foundation.dart';

abstract class VoiceServiceBase extends ChangeNotifier {
  bool get isAvailable;
  bool get isListening;
  bool get isInitializing;
  String get currentText;
  String get lastFinalText;
  String get errorMessage;
  int get celebrationNonce;
  String get debugLastError;

  Future<void> init();
  Future<void> startListening();
  Future<void> stopListening();
  Future<void> cancelListening();
}

