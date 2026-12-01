import 'package:flutter_test/flutter_test.dart';
import 'package:beej2bazaar_mobile/domain/models/farm_models.dart';

void main() {
  test('FarmPlot and UrgentItem deserialize cleanly', () {
    final farm = FarmPlot.fromJson({
      'id': 'farm-1',
      'name': 'East Field',
      'area_value': 3.5,
      'area_unit': 'acre',
      'water_source': 'Borewell',
      'irrigation_method': 'Drip',
      'district': 'Pune',
      'state': 'Maharashtra',
    });

    expect(farm.id, 'farm-1');
    expect(farm.areaValue, 3.5);
    expect(farm.irrigationMethod, 'Drip');

    final urgent = UrgentItem.fromJson({
      'id': 'u-1',
      'source': 'weather',
      'severity': 'high',
      'title': 'Heavy Rain Alert',
      'subtitle': 'Delay spraying today.',
      'action_label': 'View Weather',
      'route': '/weather',
    });

    expect(urgent.severity, 'high');
    expect(urgent.route, '/weather');
  });
}
