package ru.ithub.app;

public record MaintenanceRequestInput(long tenantId, String room, String problem, int floor, boolean fixed) {
}
