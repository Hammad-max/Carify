import 'package:firebase_auth/firebase_auth.dart';

/// Wrapper around the Firebase singletons we use so they can be looked up
/// via the Stacked locator instead of referenced directly from a viewmodel.
class FireService {
  final FirebaseAuth auth = FirebaseAuth.instance;
}
