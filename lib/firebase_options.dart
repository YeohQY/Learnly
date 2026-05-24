import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;


class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform{
    return FirebaseOptions(
      apiKey: 'AIzaSyB4tVjKCqqLxQe3RmfarkhF_FMF7uUn1NQ',
      appId: '1:632363336448:android:809bb4010898c631bae9e5',
      messagingSenderId: '632363336448',
      projectId: 'learnly-dd218',
      storageBucket: 'learnly-dd218.firebasestorage.app',
    );
  }
}