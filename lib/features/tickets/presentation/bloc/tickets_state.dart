import 'package:equatable/equatable.dart';
import '../../domain/entities/ticket_entity.dart';

class TicketsState extends Equatable {
  final bool isLoading;
  final bool isLoadingMore;
  final bool isLoadingMessages;
  final bool isSubmitting;
  final bool isReplying;
  final bool hasMore;
  final int currentPage;
  final String selectedStatus;
  final String searchQuery;
  final List<TicketEntity> tickets;
  final String? errorMessage;
  final String? submitSuccessMessage;

  const TicketsState({
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isLoadingMessages = false,
    this.isSubmitting = false,
    this.isReplying = false,
    this.hasMore = false,
    this.currentPage = 1,
    this.selectedStatus = 'All',
    this.searchQuery = '',
    this.tickets = const [],
    this.errorMessage,
    this.submitSuccessMessage,
  });

  TicketsState copyWith({
    bool? isLoading,
    bool? isLoadingMore,
    bool? isLoadingMessages,
    bool? isSubmitting,
    bool? isReplying,
    bool? hasMore,
    int? currentPage,
    String? selectedStatus,
    String? searchQuery,
    List<TicketEntity>? tickets,
    String? errorMessage,
    bool clearError = false,
    String? submitSuccessMessage,
    bool clearSubmitSuccess = false,
  }) {
    return TicketsState(
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isLoadingMessages: isLoadingMessages ?? this.isLoadingMessages,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isReplying: isReplying ?? this.isReplying,
      hasMore: hasMore ?? this.hasMore,
      currentPage: currentPage ?? this.currentPage,
      selectedStatus: selectedStatus ?? this.selectedStatus,
      searchQuery: searchQuery ?? this.searchQuery,
      tickets: tickets ?? this.tickets,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      submitSuccessMessage: clearSubmitSuccess
          ? null
          : (submitSuccessMessage ?? this.submitSuccessMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isLoadingMore,
        isLoadingMessages,
        isSubmitting,
        isReplying,
        hasMore,
        currentPage,
        selectedStatus,
        searchQuery,
        tickets,
        errorMessage,
        submitSuccessMessage,
      ];
}
