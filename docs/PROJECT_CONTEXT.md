# My Wallet Project Context

## Purpose and status

This document records the product context confirmed during the Project Context interview. It separates the current implementation state from the intended product direction. Existing implementation details are references only and do not define product requirements.

## 1. Product Vision

### Current State

- The application currently includes wallets, transactions, categories, budgets, and a dashboard.

### Target State

- Help the user understand where their money goes and recognize their spending habits.
- Serve as a financial journal that the user can review over time.
- Initially serve one individual user, with the possibility of expanding later.
- Use English as the product language.

## 2. Product Goals

### Target State

- Help the user better understand their spending habits.
- Make transaction entry quick and help the user maintain a recording habit.
- Treat the current phase as a personal trial, without a business goal.

## 3. Target Users

### Target State

- The initial user is the project owner.
- Track the user's personal income and expenses.
- Decide the appropriate breadth of personal finance management after trying the application.

## 4. Product Scope

### Target State

- Try the existing application areas first, then evaluate and decide the appropriate scope.
- The current trial is for the project owner only. Friends are not part of the current trial scope.
- Do not require importing transactions from before the user starts using the application.

## 5. Core Features

### Target State

- Enter transactions quickly, prioritizing amount and transaction type.
- Show a spending category chart, with monthly analysis as the priority.
- Support budgets and tracking of the amount used.
- Evaluate existing features during the trial; whether each remains a core feature is not yet confirmed.

## 6. Future Features

### Target State

- Consider savings goals and progress tracking in the future.
- No other future features have been identified yet.

## 7. User Experience

### Target State

- Let the user enter a transaction on one screen with only essential information.
- Organize commonly used areas in separate tabs, such as overview, transactions, and budgets.

## 8. Data Ownership

### Target State

- Each user owns and controls their own financial data.
- The user can view, edit, and delete their data in the application.
- Exporting data to a file is not currently required.

## 9. Offline Strategy

### Target State

- The current phase only needs to work offline; online functionality is not required.
- It is acceptable for data to be stored only on the current device and potentially lost if that device is lost or replaced.

## 10. Cloud Sync

### Target State

- Cloud sync is not required in the current phase, but may be considered later.

### Current State

- Project Discovery found that business data is stored locally using Drift/SQLite. Firestore is included as a dependency and initialized/registered in dependency injection, but no Firestore sync flow was found in the business repositories.

## 11. Security and Privacy

### Target State

- In-app authentication is not required for the current phase because the project owner is the only user.
- Data collection policy is out of scope for the current phase.

### Current State

- Project Discovery found Google sign-in through Firebase Auth. This implementation detail does not establish an in-app authentication requirement for the product.

## 12. Supported Platforms

### Target State

- Prioritize Android.
- Consider iOS after Android.

## 13. Product Constraints

### Target State

- No specific development constraints have been identified so far.
- The trial should not incur costs for external services.

## 14. Development Priorities

### Target State

- First evaluate the existing application areas, then choose what to work on.
- After that evaluation, prioritize making transaction entry faster.

## Confirmed Decisions

- The product should help the user understand spending habits through a financial journal.
- The initial target user is the project owner, tracking personal income and expenses.
- The current trial has no business goal and does not include friends as users.
- Try the existing application areas before finalizing product scope.
- Prioritize quick transaction entry, monthly spending category charts, and budget usage tracking.
- Transaction entry should use one screen with essential information; common areas should have separate tabs.
- Users own and can view, edit, and delete their data.
- The current phase only needs offline use; data may remain only on the device. Cloud sync can be considered later.
- Do not require importing transaction history from before the user starts using the application.
- In-app authentication and a data collection policy are out of scope for the current phase.
- Prioritize Android and consider iOS later.
- Avoid external service costs during the trial.
- Evaluate the existing application before deciding further development work; the first priority after evaluation is faster transaction entry.
- Use English as the product language.

## Open Questions

- What personal finance management scope will be most useful after hands-on evaluation?
- Should data export be supported in the future?
- Which existing application areas should remain core features after evaluation?
- Which future features, if any, should be considered beyond savings goals?
