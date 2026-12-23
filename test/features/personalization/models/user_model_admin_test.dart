import 'package:flutter_test/flutter_test.dart';
import 'package:mdmpi_mobile_app/features/personalization/models/user_model.dart';

void main() {
  group('UserModel Admin', () {
    test('only a boolean true counts', () {
      expect(UserModel.parseAdmin(true), isTrue);
      expect(UserModel.parseAdmin(false), isFalse);
      expect(UserModel.parseAdmin(null), isFalse);
      expect(UserModel.parseAdmin('true'), isFalse);
      expect(UserModel.parseAdmin(1), isFalse);
    });

    test('fromJson reads Admin; a missing field is not an admin', () {
      expect(UserModel.fromJson({'id': 'u1', 'Admin': true}).isAdmin, isTrue);
      expect(UserModel.fromJson({'id': 'u1'}).isAdmin, isFalse);
    });

    test('toJson and toMapper never write Admin back to Firestore', () {
      final user = UserModel.fromJson({'id': 'u1', 'FirstName': 'Ana', 'Admin': true});

      expect(user.toJson().containsKey('Admin'), isFalse);
      expect(user.toMapper().containsKey('Admin'), isFalse);
    });

    test('the local cache keeps Admin so a cached start still shows the panel', () {
      final user = UserModel.fromJson({'id': 'u1', 'Admin': true});

      final cached = UserModel.fromJson(user.toLocalJson());

      expect(cached.isAdmin, isTrue);
      expect(cached.id, 'u1');
    });
  });
}
