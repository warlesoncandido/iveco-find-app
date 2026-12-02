import 'package:flutter_test/flutter_test.dart';
import 'package:iveco_find/src/modules/home/pages/inventory/controllers/inventories_controller.dart';
import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

import 'fakes.dart';

void main() {
  late FakeInventoryRepository repository;
  late InventoriesController controller;

  setUp(() {
    repository = FakeInventoryRepository();
    controller = InventoriesController(
      repository: repository,
      locationRepository: FakeLocationRepository(),
    );
  });

  test('init carrega Localidades e a primeira página', () async {
    await controller.init();
    expect(controller.behaviourPage, Behaviour.success);
    expect(controller.locations.map((l) => l.nome), ['Sete Lagoas', 'Betim']);
    expect(controller.inventories, hasLength(1));
  });

  test('filtros voltam para a página 1 e vão na chamada', () async {
    controller.currentPage = 3;
    controller.setLocation('l2');
    await Future<void>.delayed(Duration.zero);
    expect(controller.currentPage, 1);
    controller.setStatus(InventoryStatus.encerrado);
    await Future<void>.delayed(Duration.zero);
    expect(repository.calls.last, 'list page=1 loc=l2 status=ENCERRADO');
  });

  test('falha na lista → error', () async {
    repository.readFailure = Failure(message: 'x');
    await controller.load();
    expect(controller.behaviourPage, Behaviour.error);
  });

  test('abrir devolve o Inventário criado e recarrega a lista', () async {
    final result = await controller.open('l1');
    expect(result.error, isNull);
    expect(result.inventory!.id, 'novo');
    expect(repository.calls, contains('open l1'));
    await Future<void>.delayed(Duration.zero);
    expect(controller.inventories.first.id, 'novo');
    expect(controller.opening, isFalse);
  });

  test('abrir com falha devolve a mensagem', () async {
    repository.failNext = Failure(
      message: 'Já existe um inventário aberto nesta localidade.',
      code: 'INVENTARIO_JA_ABERTO',
    );
    final result = await controller.open('l1');
    expect(result.inventory, isNull);
    expect(result.error, 'Já existe um inventário aberto nesta localidade.');
  });
}
