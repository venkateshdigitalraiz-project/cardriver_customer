// File generated for Firebase project: driverbooking-4b700
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return android;
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAgHTXaLpeY9Av6E4lCb2eoilxbIfN_aIo',
    appId: '1:1079703962866:android:d4b43654a9464923dabc6b',
    messagingSenderId: '1079703962866',
    projectId: 'drivonix-bf486',
    storageBucket: 'drivonix-bf486.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAgHTXaLpeY9Av6E4lCb2eoilxbIfN_aIo',
    appId: '1:1079703962866:android:d4b43654a9464923dabc6b',
    messagingSenderId: '1079703962866',
    projectId: 'drivonix-bf486',
    storageBucket: 'drivonix-bf486.firebasestorage.app',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAgHTXaLpeY9Av6E4lCb2eoilxbIfN_aIo',
    appId: '1:1079703962866:android:d4b43654a9464923dabc6b',
    messagingSenderId: '1079703962866',
    projectId: 'drivonix-bf486',
    storageBucket: 'drivonix-bf486.firebasestorage.app',
  );
}
