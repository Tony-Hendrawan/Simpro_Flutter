import 'package:equatable/equatable.dart';

import '../../domain/entities/equipment_entity.dart';
import '../../domain/entities/equipment_rental_entity.dart';

class EquipmentsState extends Equatable {
  final List<EquipmentEntity> equipments;
  final List<EquipmentRentalEntity> rentals;
  final bool loading;
  final bool fromCache;
  final String? error;
  final String? rentalsError;
  final int completedLoadId;

  const EquipmentsState({
    this.equipments = const [],
    this.rentals = const [],
    this.loading = true,
    this.fromCache = false,
    this.error,
    this.rentalsError,
    this.completedLoadId = 0,
  });

  EquipmentsState copyWith({
    List<EquipmentEntity>? equipments,
    List<EquipmentRentalEntity>? rentals,
    bool? loading,
    bool? fromCache,
    String? error,
    bool clearError = false,
    String? rentalsError,
    bool clearRentalsError = false,
    int? completedLoadId,
  }) {
    return EquipmentsState(
      equipments: equipments ?? this.equipments,
      rentals: rentals ?? this.rentals,
      loading: loading ?? this.loading,
      fromCache: fromCache ?? this.fromCache,
      error: clearError ? null : error ?? this.error,
      rentalsError: clearRentalsError
          ? null
          : rentalsError ?? this.rentalsError,
      completedLoadId: completedLoadId ?? this.completedLoadId,
    );
  }

  @override
  List<Object?> get props => [
    equipments,
    rentals,
    loading,
    fromCache,
    error,
    rentalsError,
    completedLoadId,
  ];
}
