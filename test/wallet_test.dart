import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku/models.dart';
import 'package:saku/wallet.dart';

void main() {
  test('saldo sejak pembaruan, koreksi manual, pengecualian dan gambar', () {
    WalletCard card(String id, int balance, bool included) => WalletCard(
      id: id,
      name: id,
      kind: 'Bank',
      last4: '0123',
      package: id,
      balance: balance,
      color: walletColor(id),
      since: 100,
      included: included,
      logo: Uint8List.fromList([12, 23]),
      cover: null,
    );
    final saved = WalletBook(
      [
        card('BCA', 5000000000, true),
        card('BRI', 800000, false),
        card('Tunai', -20000, true),
      ],
      {'pindah': 'BRI', 'lepas': ''},
    );
    final book = WalletBook.decode(saved.encode());
    Expense payment(String id, int time) => Expense(
      id: id,
      timestamp: time,
      amount: 35000,
      category: 'Makanan',
      merchant: 'Kopi',
      note: 'Dari BCA',
      source: 'notification',
    );
    final amounts = book.balances([
      payment('lama', 99),
      payment('sama', 100),
      payment('baru', 101),
      payment('pindah', 102),
      payment('lepas', 103),
    ]);
    expect(amounts, {'BCA': 4999965000, 'BRI': 765000, 'Tunai': -20000});
    expect(book.total(amounts), 4999945000);
    expect(book.cards.first.logo, [12, 23]);
    expect(book.cards.first.last4, '0123');
    expect(WalletBook.decode('{}').cards, isEmpty);
    expect(() => WalletBook.decode('{'), throwsFormatException);
  });
}
