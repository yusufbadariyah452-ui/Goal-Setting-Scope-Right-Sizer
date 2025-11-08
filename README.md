# Goal-Setting-Scope-Right-Sizer

A Clarity smart contract system that transforms ambitious goals into achievable milestones through intelligent scoping and sustainability checks.

## Overview

Goal-Setting-Scope-Right-Sizer helps users avoid the trap of unrealistic goal-setting by providing automated tools to:
- Convert vague ambitions into concrete, time-bound action plans
- Identify minimum viable progress points that lead to real wins
- Flag unsustainable effort levels before burnout occurs

## Smart Contracts

### 1. ambition-to-effort-translator
Converts abstract goals and "vibes" into quantifiable effort estimates with calendar scheduling capabilities.

**Core Features:**
- Goal registration with effort estimation
- Time-to-completion calculations
- Calendar integration data structures
- Progress tracking mechanisms

### 2. minimum-viable-progress-finder
Identifies the smallest actionable steps that produce meaningful progress toward larger goals.

**Core Features:**
- Milestone breakdown functionality
- MVP (Minimum Viable Progress) detection
- Achievement validation
- Step completion tracking

### 3. sustainability-checker
Analyzes goal timelines and effort requirements to detect unsustainable patterns that lead to abandonment.

**Core Features:**
- Workload sustainability analysis
- Burnout risk scoring
- Pace adjustment recommendations
- Long-term viability checks

## Architecture

The system uses three independent smart contracts that work together without direct cross-contract calls:
- Each contract maintains its own state and data structures
- Contracts use standard Clarity data types (uint, string-ascii, bool, lists, maps)
- All operations are performed through public functions with appropriate access controls

## Technical Stack

- **Language:** Clarity
- **Framework:** Clarinet
- **Testing:** Clarinet's built-in testing framework
- **Network:** Stacks blockchain

## Getting Started

### Prerequisites
- Clarinet installed ([installation guide](https://docs.hiro.so/clarinet))
- Node.js and npm (for testing)

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd Goal-Setting-Scope-Right-Sizer

# Check contracts
clarinet check

# Run tests
clarinet test
```

### Development

```bash
# Create a new contract
clarinet contract new <contract-name>

# Start Clarinet console
clarinet console

# Deploy to devnet
clarinet integrate
```

## Contract Interactions

### ambition-to-effort-translator
```clarity
;; Register a new goal
(contract-call? .ambition-to-effort-translator register-goal 
  "Learn quantum computing" 
  u100)

;; Get effort estimate
(contract-call? .ambition-to-effort-translator get-effort-estimate u1)
```

### minimum-viable-progress-finder
```clarity
;; Define MVP milestone
(contract-call? .minimum-viable-progress-finder set-mvp-milestone 
  u1 
  "Complete first quantum algorithm tutorial")

;; Mark milestone complete
(contract-call? .minimum-viable-progress-finder complete-milestone u1)
```

### sustainability-checker
```clarity
;; Analyze sustainability
(contract-call? .sustainability-checker check-sustainability 
  u1 
  u50 
  u7)

;; Get burnout risk
(contract-call? .sustainability-checker get-burnout-risk u1)
```

## Data Models

### Goal Structure
- Goal ID (uint)
- Description (string-ascii)
- Estimated effort hours (uint)
- Creation timestamp (uint)
- Status (string-ascii)
- Owner (principal)

### Milestone Structure
- Milestone ID (uint)
- Goal ID reference (uint)
- Description (string-ascii)
- Is completed (bool)
- Completion timestamp (optional uint)

### Sustainability Metrics
- Risk score (uint 0-100)
- Weekly effort cap (uint)
- Recommended pace (uint)
- Sustainability status (string-ascii)

## Use Cases

1. **Academic Learning:** Break down "learn quantum computing by Friday" into achievable daily study sessions
2. **Fitness Goals:** Transform "get fit" into specific, sustainable workout schedules
3. **Career Development:** Convert career ambitions into actionable skill-building milestones
4. **Project Management:** Ensure project timelines are realistic and team members won't burn out

## Security Considerations

- All functions include proper authorization checks using `tx-sender`
- Input validation on all public functions
- State modifications are protected against unauthorized access
- No external dependencies or cross-contract vulnerabilities

## Testing

The project includes comprehensive test coverage for:
- Goal creation and management
- Milestone tracking
- Sustainability calculations
- Edge cases and error conditions

Run tests with:
```bash
clarinet test
```

## Contributing

Contributions are welcome! Please ensure:
- All contracts pass `clarinet check`
- New features include test coverage
- Code follows Clarity best practices
- Documentation is updated

## License

MIT License

## Contact

For questions or support, please open an issue in the repository.

---

**Remember:** The best goals are the ones you actually complete. Start small, stay sustainable, and celebrate real progress.
