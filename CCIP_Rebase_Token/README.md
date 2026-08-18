# Cross-Chain rebase token

1. A protocol that allows user to deposit into a vault and in return, receiver rebase tokens that represents their underlying balance 
2. Rebase token -> balanceOf function is dynamic to show the changing balance with time.
    - Balance increases lineraly with time
    - mint token to our users every time they perform an action (minting, burning, transeferring or.......... bridging)
3. Interest rate
    - Individually set an interest rate for each user based on some global interest rate of the protocol at the time the user depoits into the vault
    - This global rate can only decrease to incentives/reward early adopters.