import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/sale.dart';

void main() {
  test('合計は、まとめ売りの値段と倍率を掛けて、端数を切り捨てる', () {
    SaleOffer offer(double factor) => SaleOffer(
      goods: [
        SaleGood(name: '石', price: 6, max: 9, factor: factor),
        SaleGood(name: '実', price: 1, unit: 3, max: 6, factor: factor),
      ],
    );
    const counts = {'石': 2, '実': 6};
    expect(offer(1).total(counts), 14);
    expect(offer(1.1).total(counts), 15);
    // 100×1.15 は、小数の誤差があっても 115
    expect(
      const SaleOffer(
        goods: [SaleGood(name: '石', price: 100, max: 1, factor: 1.15)],
      ).total({'石': 1}),
      115,
    );
    expect(offer(1).total(const {}), 0);
  });
}
