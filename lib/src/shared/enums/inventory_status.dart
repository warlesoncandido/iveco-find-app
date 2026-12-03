import 'package:flutter/material.dart';
import 'package:iveco_find/l10n/app_localizations.dart';

/// Status do Inventário (`StatusInventario` da API).
enum InventoryStatus {
  aberto('ABERTO', Colors.blue),
  encerrado('ENCERRADO', Colors.green),
  cancelado('CANCELADO', Colors.grey);

  final String value;
  final Color color;

  const InventoryStatus(this.value, this.color);

  String label(AppLocalizations l) => switch (this) {
    InventoryStatus.aberto => l.inventoryStatusOpen,
    InventoryStatus.encerrado => l.inventoryStatusClosed,
    InventoryStatus.cancelado => l.inventoryStatusCanceled,
  };

  static InventoryStatus fromValue(String value) {
    return InventoryStatus.values.firstWhere((e) => e.value == value);
  }
}

/// Divergência gravada no encerramento (`DivergenciaInventario` da API).
enum InventoryDivergence {
  naoEncontrado('NAO_ENCONTRADO'),
  foraDoLugar('FORA_DO_LUGAR');

  final String value;

  const InventoryDivergence(this.value);

  String label(AppLocalizations l) => switch (this) {
    InventoryDivergence.naoEncontrado => l.inventoryDivergenceNotFound,
    InventoryDivergence.foraDoLugar => l.inventoryDivergenceOutOfPlace,
  };

  static InventoryDivergence? fromValue(String? value) {
    if (value == null) return null;
    return InventoryDivergence.values.firstWhere((e) => e.value == value);
  }
}

/// Situação de um item do Inventário (`SituacaoItemInventario` da API).
enum InventoryItemSituation {
  /// Não marcado (Inventário aberto ou cancelado).
  pendente('PENDENTE'),

  /// Marcado no Setor esperado.
  encontrado('ENCONTRADO'),

  /// Marcado em outro Setor.
  foraDoLugar('FORA_DO_LUGAR'),

  /// Divergência gravada no encerramento.
  naoEncontrado('NAO_ENCONTRADO');

  final String value;

  const InventoryItemSituation(this.value);

  String label(AppLocalizations l) => switch (this) {
    InventoryItemSituation.pendente => l.inventorySituationPending,
    InventoryItemSituation.encontrado => l.inventorySituationFound,
    InventoryItemSituation.foraDoLugar => l.inventoryDivergenceOutOfPlace,
    InventoryItemSituation.naoEncontrado => l.inventoryDivergenceNotFound,
  };

  /// Situações que fazem sentido no filtro para o status do Inventário.
  static List<InventoryItemSituation> forStatus(InventoryStatus status) =>
      switch (status) {
        InventoryStatus.encerrado => const [
          encontrado,
          foraDoLugar,
          naoEncontrado,
        ],
        _ => const [pendente, encontrado, foraDoLugar],
      };

  static InventoryItemSituation fromValue(String value) {
    return InventoryItemSituation.values.firstWhere((e) => e.value == value);
  }
}
