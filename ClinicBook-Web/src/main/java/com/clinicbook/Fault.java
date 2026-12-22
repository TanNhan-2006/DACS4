package com.clinicbook;

final class Fault extends RuntimeException {
    final String code;

    Fault(String code, String message) {
        super(message);
        this.code = code;
    }
}
