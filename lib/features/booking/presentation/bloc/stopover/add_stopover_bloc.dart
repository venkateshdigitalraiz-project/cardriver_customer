import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/datasources/route_remote_datasource.dart';
import '../../../data/datasources/stopover_local_datasource.dart';
import '../../../domain/entities/route_option_entity.dart';
import '../../../domain/entities/stopover_entity.dart';
import 'add_stopover_event.dart';
import 'add_stopover_state.dart';

class AddStopoverBloc extends Bloc<AddStopoverEvent, AddStopoverState> {
  final RouteRemoteDataSource _routeDataSource;
  final StopoverLocalDataSource _localDataSource;

  AddStopoverBloc({
    RouteRemoteDataSource? routeDataSource,
    StopoverLocalDataSource? localDataSource,
  }) : _routeDataSource = routeDataSource ?? RouteRemoteDataSource(),
       _localDataSource = localDataSource ?? StopoverLocalDataSource(),
       super(const AddStopoverState()) {
    on<InitializeStopoverEvent>(_onInitialize);
    on<UpdateOriginLocationEvent>(_onUpdateOrigin);
    on<UpdateDestinationLocationEvent>(_onUpdateDestination);
    on<AddStopoverLocationEvent>(_onAddStopover);
    on<UpdateStopoverLocationEvent>(_onUpdateStopover);
    on<RemoveStopoverLocationEvent>(_onRemoveStopover);
    on<ReorderStopoverLocationEvent>(_onReorderStopover);
    on<ConfirmStopoverEvent>(_onConfirm);
    on<FetchRouteOptionsEvent>(_onFetchRouteOptions);
    on<SelectRouteTypeEvent>(_onSelectRouteType);
  }

  Future<void> _onInitialize(
    InitializeStopoverEvent event,
    Emitter<AddStopoverState> emit,
  ) async {
    final List<StopoverEntity> stopovers = List<StopoverEntity>.from(
      event.initialStopovers,
    );
    if (stopovers.isEmpty) {
      await _localDataSource.clearStopovers();
    } else {
      await _localDataSource.saveStopovers(stopovers);
    }

    emit(
      state.copyWith(
        originAddress: event.originAddress,
        originLat: event.originLat,
        originLng: event.originLng,
        destinationAddress: event.destinationAddress,
        destinationLat: event.destinationLat,
        destinationLng: event.destinationLng,
        stopovers: stopovers,
        status: AddStopoverStatus.editing,
      ),
    );
    if (event.originLat != null &&
        event.originLng != null &&
        event.destinationLat != null &&
        event.destinationLng != null) {
      add(const FetchRouteOptionsEvent());
    }
  }

  void _onUpdateOrigin(
    UpdateOriginLocationEvent event,
    Emitter<AddStopoverState> emit,
  ) {
    emit(
      state.copyWith(
        originAddress: event.address,
        originLat: event.lat,
        originLng: event.lng,
        status: AddStopoverStatus.editing,
      ),
    );
    if (state.hasDestinationCoords) {
      add(const FetchRouteOptionsEvent());
    }
  }

  void _onUpdateDestination(
    UpdateDestinationLocationEvent event,
    Emitter<AddStopoverState> emit,
  ) {
    emit(
      state.copyWith(
        destinationAddress: event.address,
        destinationLat: event.lat,
        destinationLng: event.lng,
        status: AddStopoverStatus.editing,
      ),
    );
    if (state.hasOriginCoords) {
      add(const FetchRouteOptionsEvent());
    }
  }

  Future<void> _onFetchRouteOptions(
    FetchRouteOptionsEvent event,
    Emitter<AddStopoverState> emit,
  ) async {
    if (!state.hasOriginCoords || !state.hasDestinationCoords) return;

    emit(state.copyWith(isLoadingRoutes: true));

    final options = await _routeDataSource.fetchRouteOptions(
      originLat: state.originLat!,
      originLng: state.originLng!,
      destinationLat: state.destinationLat!,
      destinationLng: state.destinationLng!,
    );

    if (options.isEmpty) {
      emit(state.copyWith(isLoadingRoutes: false));
      return;
    }

    final firstRoute = options.first;
    List<RouteCoordinateEntity> polyline = firstRoute.polylinePoints;
    if (state.stopovers.isNotEmpty) {
      final customPolyline = await _routeDataSource.fetchPolylineWithWaypoints(
        originLat: state.originLat!,
        originLng: state.originLng!,
        destinationLat: state.destinationLat!,
        destinationLng: state.destinationLng!,
        stopovers: state.stopovers,
      );
      if (customPolyline.isNotEmpty) {
        polyline = customPolyline;
      }
    }

    emit(
      state.copyWith(
        routeOptions: options,
        selectedRouteId: firstRoute.id,
        activePolyline: polyline,
        isLoadingRoutes: false,
      ),
    );
  }

  Future<void> _onSelectRouteType(
    SelectRouteTypeEvent event,
    Emitter<AddStopoverState> emit,
  ) async {
    RouteOptionEntity? selected;
    for (final option in state.routeOptions) {
      if (option.id == event.routeOptionId) {
        selected = option;
        break;
      }
    }
    if (selected == null) return;

    emit(
      state.copyWith(
        selectedRouteId: selected.id,
        activePolyline: selected.polylinePoints,
        status: AddStopoverStatus.editing,
      ),
    );

    if (state.stopovers.isNotEmpty) {
      await _refreshPolylineForStopovers(state.stopovers, emit);
    }
  }

  Future<void> _refreshPolylineForStopovers(
    List<StopoverEntity> stopovers,
    Emitter<AddStopoverState> emit,
  ) async {
    if (!state.hasOriginCoords || !state.hasDestinationCoords) return;
    final polyline = await _routeDataSource.fetchPolylineWithWaypoints(
      originLat: state.originLat!,
      originLng: state.originLng!,
      destinationLat: state.destinationLat!,
      destinationLng: state.destinationLng!,
      stopovers: stopovers,
    );
    if (polyline.isNotEmpty) {
      emit(state.copyWith(activePolyline: polyline));
    }
  }

  Future<void> _onAddStopover(
    AddStopoverLocationEvent event,
    Emitter<AddStopoverState> emit,
  ) async {
    final newStopover = StopoverEntity(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      address: event.address,
      lat: event.lat,
      lng: event.lng,
      state: event.state,
    );
    final updated = List<StopoverEntity>.from(state.stopovers)..add(newStopover);
    await _localDataSource.saveStopovers(updated);
    emit(
      state.copyWith(
        stopovers: updated,
        status: AddStopoverStatus.editing,
      ),
    );
    await _refreshPolylineForStopovers(updated, emit);
  }

  Future<void> _onUpdateStopover(
    UpdateStopoverLocationEvent event,
    Emitter<AddStopoverState> emit,
  ) async {
    if (event.index < 0 || event.index >= state.stopovers.length) return;
    final updated = List<StopoverEntity>.from(state.stopovers);
    updated[event.index] = updated[event.index].copyWith(
      address: event.address,
      lat: event.lat,
      lng: event.lng,
      state: event.state,
    );
    await _localDataSource.saveStopovers(updated);
    emit(
      state.copyWith(
        stopovers: updated,
        status: AddStopoverStatus.editing,
      ),
    );
    await _refreshPolylineForStopovers(updated, emit);
  }

  Future<void> _onRemoveStopover(
    RemoveStopoverLocationEvent event,
    Emitter<AddStopoverState> emit,
  ) async {
    if (event.index < 0 || event.index >= state.stopovers.length) return;
    final updated = List<StopoverEntity>.from(state.stopovers)
      ..removeAt(event.index);
    await _localDataSource.saveStopovers(updated);
    emit(
      state.copyWith(
        stopovers: updated,
        status: AddStopoverStatus.editing,
      ),
    );
    await _refreshPolylineForStopovers(updated, emit);
  }

  Future<void> _onReorderStopover(
    ReorderStopoverLocationEvent event,
    Emitter<AddStopoverState> emit,
  ) async {
    final updated = List<StopoverEntity>.from(state.stopovers);
    int newIndex = event.newIndex;
    if (event.oldIndex < newIndex) {
      newIndex -= 1;
    }
    if (event.oldIndex < 0 ||
        event.oldIndex >= updated.length ||
        newIndex < 0 ||
        newIndex >= updated.length) {
      return;
    }
    final item = updated.removeAt(event.oldIndex);
    updated.insert(newIndex, item);
    await _localDataSource.saveStopovers(updated);
    emit(
      state.copyWith(
        stopovers: updated,
        status: AddStopoverStatus.editing,
      ),
    );
    await _refreshPolylineForStopovers(updated, emit);
  }

  Future<void> _onConfirm(
    ConfirmStopoverEvent event,
    Emitter<AddStopoverState> emit,
  ) async {
    await _localDataSource.saveStopovers(state.stopovers);
    emit(state.copyWith(status: AddStopoverStatus.confirmed));
  }
}
