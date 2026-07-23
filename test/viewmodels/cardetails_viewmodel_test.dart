// Unit tests for CardetailsViewModel.isOwner — pure logic, no Firebase or HTTP.
//
// Why this matters: `isOwner` is the gate between "this is my car (show
// Delete + Mark Sold buttons)" and "someone else's car (show Chat button)".
// Get this wrong and either a seller can't manage their own listing, or a
// buyer can hit the (admin-only) statuschange endpoint and get a 403.

import 'package:carify/app/app.locator.dart';
import 'package:carify/ui/views/cardetails/cardetails_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';

import '../helpers/test_helpers.dart';

void main() {
  group('CardetailsViewModel.isOwner -', () {
    setUp(() => registerServices());
    tearDown(() => locator.reset());

    test('returns false when SharedPreferences is empty', () {
      final prefs = getAndRegisterShareprefsService();
      when(prefs.readString('firebaseUid')).thenReturn('');
      final vm = CardetailsViewModel();

      expect(vm.isOwner('some-other-uid'), isFalse);
    });

    test("returns false when stored uid is the literal 'null' string", () {
      // The login flow used to write `'null'` into shared_prefs before the
      // firebaseUid migration; defend against the legacy value.
      final prefs = getAndRegisterShareprefsService();
      when(prefs.readString('firebaseUid')).thenReturn('null');
      final vm = CardetailsViewModel();

      expect(vm.isOwner('null'), isFalse);
    });

    test('returns false when ownerUid is null', () {
      final prefs = getAndRegisterShareprefsService();
      when(prefs.readString('firebaseUid')).thenReturn('my-uid');
      final vm = CardetailsViewModel();

      expect(vm.isOwner(null), isFalse);
    });

    test('returns false when uids differ', () {
      final prefs = getAndRegisterShareprefsService();
      when(prefs.readString('firebaseUid')).thenReturn('my-uid');
      final vm = CardetailsViewModel();

      expect(vm.isOwner('not-my-uid'), isFalse);
    });

    test('returns true when uids match exactly', () {
      final prefs = getAndRegisterShareprefsService();
      when(prefs.readString('firebaseUid')).thenReturn('my-uid');
      final vm = CardetailsViewModel();

      expect(vm.isOwner('my-uid'), isTrue);
    });
  });
}
