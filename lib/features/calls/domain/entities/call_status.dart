enum CallStatus { ringing, accepted, rejected, ended, missed, cancelled }

enum CallType { audio, video }

extension CallStatusX on CallStatus {
  String toShortString() => toString().split('.').last;

  static CallStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'accepted':
        return CallStatus.accepted;
      case 'rejected':
        return CallStatus.rejected;
      case 'ended':
        return CallStatus.ended;
      case 'missed':
        return CallStatus.missed;
      case 'cancelled':
        return CallStatus.cancelled;
      case 'ringing':
      default:
        return CallStatus.ringing;
    }
  }
}

extension CallTypeX on CallType {
  String toShortString() => toString().split('.').last;

  static CallType fromString(String value) {
    switch (value.toLowerCase()) {
      case 'video':
        return CallType.video;
      case 'audio':
      default:
        return CallType.audio;
    }
  }
}
