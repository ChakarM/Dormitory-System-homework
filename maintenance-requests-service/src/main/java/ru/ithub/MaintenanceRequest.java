package ru.ithub.app;

public record MaintenanceRequest(long id, long tenantId, String room, String problem, int floor, boolean fixed) {
}
