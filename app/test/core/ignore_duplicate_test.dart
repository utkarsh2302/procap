import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/ignore_duplicate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('a row that is already there counts as done', () async {
    await ignoreDuplicate(Future<void>.error(const PostgrestException(message: 'duplicate key', code: '23505')));
  });

  test('any other refusal is passed on', () async {
    expect(
      ignoreDuplicate(Future<void>.error(const PostgrestException(message: 'denied', code: '42501'))),
      throwsA(isA<PostgrestException>().having((error) => error.code, 'code', '42501')),
    );
  });
}
