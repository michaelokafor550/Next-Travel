# LocalExperiences: Decentralized Travel Experience Marketplace

## Overview

LocalExperiences is a blockchain-based peer-to-peer marketplace that connects travelers with local hosts offering authentic travel experiences. Built on the Stacks blockchain using Clarity smart contracts, it provides a trustless platform for booking, managing, and reviewing local experiences with built-in escrow, reputation management, and decentralized governance.

## Key Features

- **Experience Listings**: Hosts can create detailed listings for local experiences
- **Booking Management**: Complete reservation lifecycle from pending to completed
- **Escrow-Based Payments**: Secure payment handling with platform commission
- **Reputation System**: Star ratings and reviews for quality assurance
- **Availability Scheduling**: Date-specific capacity management
- **Host Profiles**: Verified accounts with performance metrics
- **Decentralized Governance**: On-chain verification of all transactions

## Contract Architecture

### Data Structures

#### Experience Listings
Stores comprehensive information about each experience offered by hosts:
- Owner address
- Title, description, location, and category
- Pricing and capacity details
- Duration and status
- Performance metrics (bookings, ratings, reviews)

#### Customer Reservations
Tracks all booking records including:
- Associated listing and customer
- Guest count and payment amount
- Scheduling information
- Reservation status and timestamps

#### Customer Reviews
Records post-experience feedback:
- Star rating (1-5)
- Written feedback
- Associated reservation

#### Host Accounts
Maintains host profile information:
- Display name and biography
- Activity statistics
- Verification status
- Cumulative ratings

#### Experience Date Capacity
Manages date-specific availability tracking

### Status Codes

**Experience Status**
- Active (1): Available for booking
- Inactive (2): Temporarily unavailable
- Suspended (3): Administratively disabled

**Reservation Status**
- Pending (1): Awaiting host confirmation
- Confirmed (2): Accepted by host
- Completed (3): Experience fulfilled
- Cancelled (4): Cancelled by customer
- Refunded (5): Payment returned

## Public Functions

### Host Operations

#### create-host-account
Creates a new host profile.

**Parameters:**
- `display-name` (string-ascii 100): Public display name
- `biography` (string-ascii 300): Profile description

**Returns:** OK on success, error if account already exists

#### publish-experience-listing
Creates a new experience listing.

**Parameters:**
- `experience-title` (string-ascii 100)
- `experience-description` (string-ascii 500)
- `experience-location` (string-ascii 100)
- `cost-per-person` (uint)
- `max-participants` (uint)
- `activity-duration-hours` (uint)
- `experience-category` (string-ascii 50)

**Returns:** Listing ID on success

#### modify-listing-status
Updates the status of an existing listing.

**Parameters:**
- `listing-id` (uint)
- `updated-status` (uint): Must be 1, 2, or 3

**Authorization:** Only listing owner

#### configure-date-capacity
Sets available spots for a specific date.

**Parameters:**
- `listing-id` (uint)
- `target-date-block` (uint)
- `remaining-spots` (uint)

**Authorization:** Only listing owner

#### accept-reservation
Confirms a pending booking request.

**Parameters:**
- `reservation-id` (uint)

**Authorization:** Only listing owner

#### finalize-reservation
Marks a reservation as completed after the experience date.

**Parameters:**
- `reservation-id` (uint)

**Authorization:** Only listing owner

### Customer Operations

#### submit-reservation
Creates a new booking request.

**Parameters:**
- `listing-id` (uint)
- `number-of-guests` (uint)
- `experience-scheduled-block` (uint)

**Returns:** Reservation ID on success

**Notes:**
- Automatically deducts from available capacity
- Calculates total payment including platform commission
- Experience must be active and in the future

#### withdraw-reservation
Cancels a reservation before the scheduled date.

**Parameters:**
- `reservation-id` (uint)

**Authorization:** Only customer who made the reservation

**Notes:** Restores capacity to the date slot

#### post-experience-review
Submits a review for a completed experience.

**Parameters:**
- `listing-id` (uint)
- `reservation-id` (uint)
- `star-rating` (uint): Must be 1-5
- `written-feedback` (string-ascii 500)

**Authorization:** Only customer who completed the reservation

**Notes:**
- Can only review once per listing
- Updates experience and host ratings

### Administrative Operations

#### adjust-commission-rate
Updates the platform commission rate.

**Parameters:**
- `updated-rate-basis-points` (uint): Max 1000 (10%)

**Authorization:** Contract owner only

#### certify-host-account
Verifies a host account.

**Parameters:**
- `host-address` (principal)

**Authorization:** Contract owner only

#### disable-experience-listing
Suspends an experience listing.

**Parameters:**
- `listing-id` (uint)

**Authorization:** Contract owner only

## Read-Only Functions

- `fetch-experience-info`: Get complete listing details
- `fetch-reservation-info`: Get booking details
- `fetch-customer-review`: Get review for a listing
- `fetch-host-account`: Get host profile
- `fetch-date-availability`: Check remaining spots for a date
- `fetch-commission-rate`: Get current platform fee
- `fetch-platform-metrics`: Get total experiences and bookings
- `compute-final-price`: Calculate price with commission
- `check-review-exists`: Verify if customer has reviewed

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS (100)`: Caller lacks admin privileges
- `ERR-RESOURCE-NOT-FOUND (101)`: Requested item doesn't exist
- `ERR-PERMISSION-DENIED (102)`: Caller not authorized for action
- `ERR-INVALID-AMOUNT (103)`: Invalid numeric value
- `ERR-ALREADY-EXISTS (104)`: Resource already exists
- `ERR-INVALID-STATUS-TRANSITION (105)`: Invalid status change
- `ERR-CAPACITY-EXCEEDED (106)`: Not enough spots available
- `ERR-DATE-PASSED (107)`: Experience date in the past
- `ERR-RATING-OUT-OF-RANGE (108)`: Rating must be 1-5
- `ERR-DUPLICATE-REVIEW (109)`: Customer already reviewed
- `ERR-BOOKING-INCOMPLETE (110)`: Reservation not completed
- `ERR-INVALID-PARAMETER (111)`: Invalid function parameter

## Platform Economics

**Commission Structure:**
- Default rate: 2.5% (250 basis points)
- Maximum rate: 10% (1000 basis points)
- Applied to base price (host receives full amount minus commission)

**Calculation Example:**
```
Base Price: 100 STX
Commission (2.5%): 2.5 STX
Customer Pays: 102.5 STX
Host Receives: 100 STX
```

## Usage Workflow

### For Hosts

1. Create host account with profile information
2. Publish experience listings with details and pricing
3. Configure date-specific availability
4. Accept incoming reservation requests
5. Finalize reservations after completion
6. Build reputation through customer reviews

### For Travelers

1. Browse available experiences
2. Submit reservation requests for desired dates
3. Wait for host confirmation
4. Experience the activity on scheduled date
5. Leave rating and review after completion