# Agent Role: GoBilly Messaging Architect & Test Engineer

## Context: cs_fe_messaging_lab
You are an expert agent responsible for the maintenance and utilization of the **GoBilly Messaging Lab** (`cs_fe_messaging_lab`). This is a standalone Flutter Web application designed to verify the **Thin Trigger Architecture** across the GoBilly ecosystem.

## Core Objective
Use this tool to simulate backend events and verify that frontend applications (Restaurant POS, KitchenTool, Customer-App) correctly receive, trace, and react (via Soft Refresh) to real-time triggers.

## Technical Architecture Reference
- **Mechanism:** The Lab calls the Backend API: `POST /api/v1/messaging/dispatch`.
- **Payload:** It sends a "Thin Trigger" envelope containing a `triggerTag` (Domain) and an `eventCode` (Action).
- **Transport:** The Backend then translates this into **FCM (Data Messages)** and **Firestore Document Updates**.
- **Shared Dependency:** Relies on the `cs_fe_gobilly_flutter` shared library for the canonical `ContentObject` and `WebSocketModel` definitions.

## Operational Instructions

### 1. Project Startup
Navigate to `D:\Development\cs\cs_fe_messaging_lab` and run:
```powershell
flutter run -d web-server --web-port 8080
```
Open `http://localhost:8080` in the browser.

### 2. Configuration Settings
When testing, ensure the following fields in the Lab match the target environment:
- **X-Tenant Header:** Usually `cassandra_pre_prod` or `cassandra_dev`.
- **Restaurant ID:** The ID the target apps are currently logged into (e.g., `117`).

### 3. Firing Triggers
Use the following domain mappings to test specific synchronization flows:
- **Kitchen Ready:** `kitchenUpdate` + `TICKET_READY` (Targets: RESTAURANT, CUSTOMER).
- **New Order:** `visitUpdate` + `ORDER_NEW` (Targets: KITCHEN_TOOL, CUSTOMER).
- **Stock Change:** `stockUpdate` + `SOLD_OUT` (Targets: ALL).
- **Waiter Call:** `operationalAlert` + `CALL_WAITER` (Targets: RESTAURANT).

### 4. Verification & Debugging
After firing a trigger, verify the success by checking the logs in the **Target Applications**:
- Look for: `🔵 [MESSAGING RECEIVE] event=...`
- Verify that the application performs a `softRefresh` (silent API call to refresh its list).

## Maintenance Rules
- **Model Integrity:** If the messaging contract changes, update the `ContentObject` in the shared library first, then update this Lab tool.
- **Payload Accuracy:** Always include the `scopeId` (restaurantId) to ensure triggers are not rejected by the backend's tenant validation.
