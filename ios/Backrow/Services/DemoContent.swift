import Foundation

/// Built-in samples so the whole app works with no server and no key (demo mode).
enum DemoContent {
    /// A lecture pack for recordings and audio, a reading pack for PDFs, and the closer of the two for pasted text.
    static func pack(for source: PackSource, title: String, text: String) -> PackPayload {
        switch source {
        case .recording, .audioFile:
            return economics
        case .pdf:
            return revolution
        case .text:
            return text.localizedCaseInsensitiveContains("revolution") ? revolution : economics
        }
    }

    static func answer(to question: String, in pack: SavedPack) -> AskAnswer {
        let q = question.lowercased()
        if pack.payload.course == "Economics" {
            if q.contains("shift") || q.contains("movement") {
                return AskAnswer(answer: "A movement along the curve happens when the good's own price changes. A shift happens when something else changes, like income, tastes or the price of a related good.\n\nThe lecturer's example was coffee: a price rise moves you along the demand curve, but a study saying coffee is healthy shifts the whole curve right.", inMaterial: true)
            }
            if q.contains("elastic") {
                return AskAnswer(answer: "Price elasticity of demand is the percentage change in quantity demanded divided by the percentage change in price. Above 1 in absolute value is elastic, below 1 is inelastic.\n\nThe lecture used insulin as the inelastic example and one brand of cereal as the elastic one.", inMaterial: true)
            }
            if q.contains("quiz") {
                return AskAnswer(answer: "Here's one: if a price ceiling is set below the equilibrium price, what happens to the quantity supplied, and what does that create?", inMaterial: true)
            }
        }
        return AskAnswer(answer: "This is demo mode, so answers come from a short built-in list. Try asking about shifts versus movements, elasticity, or say \"quiz me\".\n\nWith the server connected, Backrow answers any question from the lecture itself.", inMaterial: false)
    }

    /// Used in demo mode when the recording can't be transcribed (for example on the Simulator).
    static let sampleTranscript = """
    Okay, let's get started. Today is supply and demand, which honestly is most of what you need for the first midterm. So the law of demand says that when the price of a good goes up, people buy less of it, holding everything else constant. That last part matters. Ceteris paribus. Now if I draw price on the vertical axis and quantity on the horizontal, demand slopes down. Supply slopes up, because at a higher price producers are willing to make more. Where they cross is the equilibrium price and quantity. This will be on the exam: a change in the good's own price is a movement along the curve. A change in anything else, income, tastes, prices of related goods, number of buyers, expectations, shifts the whole curve. Example, coffee. Price goes up, movement along demand. A study comes out saying coffee is good for you, demand shifts right. Elasticity next time, but quickly, price elasticity of demand is percent change in quantity over percent change in price. Insulin, very inelastic. One brand of cereal, very elastic. Last thing, price ceilings. If the government sets a maximum price below equilibrium, quantity demanded goes up, quantity supplied goes down, and you get a shortage. Rent control is the classic case. Problem set three is due Friday.
    """

    static let economics = PackPayload(
        title: "Supply, demand and equilibrium",
        course: "Economics",
        summary: [
            "The lecture introduced the law of demand and the law of supply and showed how they set a market's equilibrium price and quantity.",
            "The key distinction is between moving along a curve, caused by the good's own price, and shifting the whole curve, caused by anything else.",
            "It previewed price elasticity of demand and ended with price ceilings, which create shortages when set below equilibrium.",
        ],
        sections: [
            .init(heading: "The law of demand",
                  points: [
                      "When a good's price rises, the quantity demanded falls, holding everything else constant (ceteris paribus).",
                      "Drawn with price on the vertical axis and quantity on the horizontal, the demand curve slopes down.",
                      "It slopes down because buyers switch to substitutes and their money buys less as prices rise.",
                  ],
                  example: ""),
            .init(heading: "The law of supply",
                  points: [
                      "At a higher price, producers are willing to supply more, so the supply curve slopes up.",
                      "Higher prices make more production worth its cost and draw in new sellers.",
                  ],
                  example: ""),
            .init(heading: "Equilibrium",
                  points: [
                      "Equilibrium is where the supply and demand curves cross.",
                      "At the equilibrium price, the quantity buyers want equals the quantity sellers offer.",
                      "Above it there's a surplus that pushes the price down; below it a shortage pushes the price up.",
                  ],
                  example: ""),
            .init(heading: "Movements versus shifts",
                  points: [
                      "A change in the good's own price moves along the existing curve.",
                      "A change in anything else shifts the whole curve.",
                      "Demand shifters: income, tastes, prices of related goods, number of buyers, expectations.",
                      "A rightward shift means more is demanded at every price.",
                  ],
                  example: "Coffee: a price rise is a movement along demand. A study saying coffee is healthy shifts demand to the right."),
            .init(heading: "Price elasticity of demand",
                  points: [
                      "Elasticity = % change in quantity demanded ÷ % change in price.",
                      "Inelastic goods barely respond to price; elastic goods respond a lot.",
                      "Covered in full next lecture.",
                  ],
                  example: "Insulin is very inelastic. One brand of cereal is very elastic, because there are many substitutes."),
            .init(heading: "Price ceilings",
                  points: [
                      "A price ceiling is a legal maximum price.",
                      "Set below equilibrium, it raises quantity demanded and lowers quantity supplied.",
                      "The gap between them is a shortage.",
                  ],
                  example: "Rent control is the classic case: more people want apartments at the capped rent than landlords offer."),
        ],
        keyTerms: [
            .init(term: "Law of demand", definition: "As price rises, quantity demanded falls, all else equal."),
            .init(term: "Law of supply", definition: "As price rises, quantity supplied rises, all else equal."),
            .init(term: "Ceteris paribus", definition: "Holding everything else constant."),
            .init(term: "Equilibrium", definition: "The price and quantity where supply and demand cross."),
            .init(term: "Shortage", definition: "Quantity demanded exceeds quantity supplied at the current price."),
            .init(term: "Price elasticity of demand", definition: "% change in quantity demanded divided by % change in price."),
            .init(term: "Price ceiling", definition: "A legal maximum price for a good."),
        ],
        mindMap: .init(center: "Supply and demand", branches: [
            .init(label: "Demand", children: ["Slopes down", "Ceteris paribus", "Shifters: income, tastes"]),
            .init(label: "Supply", children: ["Slopes up", "Higher price, more output"]),
            .init(label: "Equilibrium", children: ["Curves cross", "Surplus pushes down", "Shortage pushes up"]),
            .init(label: "Movement vs shift", children: ["Own price: movement", "Anything else: shift", "Coffee example"]),
            .init(label: "Elasticity", children: ["%ΔQ ÷ %ΔP", "Insulin inelastic", "Cereal elastic"]),
            .init(label: "Price ceilings", children: ["Below equilibrium", "Causes shortage", "Rent control"]),
        ]),
        flagged: [
            "Supply and demand is most of what you need for the first midterm.",
            "Movement along a curve versus a shift of the curve will be on the exam.",
            "Problem set 3 is due Friday.",
        ],
        flashcards: [
            .init(front: "Law of demand", back: "When a good's price rises, the quantity demanded falls, holding everything else constant."),
            .init(front: "Why does the supply curve slope up?", back: "At higher prices, producing more is worth the cost, so producers supply more."),
            .init(front: "Equilibrium", back: "The price and quantity where the supply and demand curves cross."),
            .init(front: "What causes a movement along the demand curve?", back: "A change in the good's own price."),
            .init(front: "What causes the demand curve to shift?", back: "A change in anything other than the good's price: income, tastes, related prices, number of buyers, expectations."),
            .init(front: "A study says coffee is healthy. Movement or shift?", back: "A shift: demand for coffee shifts right."),
            .init(front: "Price elasticity of demand formula", back: "% change in quantity demanded ÷ % change in price."),
            .init(front: "Example of a very inelastic good", back: "Insulin: people buy about the same amount whatever the price."),
            .init(front: "Price ceiling below equilibrium causes", back: "A shortage: quantity demanded rises and quantity supplied falls."),
            .init(front: "Classic example of a price ceiling", back: "Rent control."),
            .init(front: "What happens above the equilibrium price?", back: "A surplus, which pushes the price down."),
            .init(front: "Ceteris paribus", back: "Latin for holding everything else constant."),
        ],
        quiz: [
            .init(question: "The price of coffee rises. What happens on the demand curve?",
                  options: ["The curve shifts left", "A movement up along the curve", "The curve shifts right", "Nothing changes"],
                  answerIndex: 1, explanation: "A change in the good's own price is a movement along the existing curve."),
            .init(question: "Which of these shifts the demand for a normal good to the right?",
                  options: ["A fall in its price", "A rise in buyers' income", "A rise in its price", "A fall in the number of buyers"],
                  answerIndex: 1, explanation: "Income is a demand shifter; more income means more demanded at every price."),
            .init(question: "A price ceiling set below equilibrium leads to",
                  options: ["A surplus", "No change", "A shortage", "Higher prices"],
                  answerIndex: 2, explanation: "Quantity demanded rises and quantity supplied falls, leaving a shortage."),
            .init(question: "Price falls 10% and quantity demanded rises 2%. Demand is",
                  options: ["Elastic", "Inelastic", "Unit elastic", "Perfectly elastic"],
                  answerIndex: 1, explanation: "Elasticity is 2 ÷ 10 = 0.2, below 1, so demand is inelastic."),
            .init(question: "At a price above equilibrium, the market has",
                  options: ["A shortage", "A surplus", "Equilibrium", "A price ceiling"],
                  answerIndex: 1, explanation: "Sellers offer more than buyers want, so there's a surplus and the price falls."),
        ],
        sample: true
    )

    static let revolution = PackPayload(
        title: "The French Revolution, 1789 to 1794",
        course: "European History",
        summary: [
            "The reading traces how a royal debt crisis became a revolution that ended the monarchy.",
            "It moves from the Estates-General and the Tennis Court Oath to the storming of the Bastille and the Declaration of the Rights of Man.",
            "It closes with the radical phase: war, the execution of Louis XVI and the Terror under Robespierre.",
        ],
        sections: [
            .init(heading: "Causes",
                  points: [
                      "France was deep in debt after the Seven Years' War and support for the American Revolution.",
                      "The Third Estate, most of the population, carried most of the tax burden.",
                      "Poor harvests in 1788 drove bread prices up.",
                      "Enlightenment ideas questioned the divine right of kings.",
                  ],
                  example: ""),
            .init(heading: "1789: from Estates to Assembly",
                  points: [
                      "Louis XVI called the Estates-General in May 1789 to raise taxes.",
                      "The Third Estate declared itself the National Assembly in June.",
                      "In the Tennis Court Oath they swore not to part until France had a constitution.",
                      "Parisians stormed the Bastille on 14 July 1789.",
                      "The Declaration of the Rights of Man and of the Citizen followed in August.",
                  ],
                  example: ""),
            .init(heading: "The radical phase",
                  points: [
                      "France went to war with Austria in 1792.",
                      "The monarchy was abolished in September 1792.",
                      "Louis XVI was executed in January 1793.",
                      "The Committee of Public Safety, led by Robespierre, ran the Terror from 1793 to 1794.",
                      "Robespierre was overthrown and executed in July 1794 (Thermidor).",
                  ],
                  example: ""),
        ],
        keyTerms: [
            .init(term: "Estates-General", definition: "An assembly of the three estates: clergy, nobility and everyone else."),
            .init(term: "Third Estate", definition: "Everyone who was not clergy or nobility, most of the population."),
            .init(term: "Tennis Court Oath", definition: "The National Assembly's June 1789 vow to stay until France had a constitution."),
            .init(term: "The Terror", definition: "1793 to 1794 period of mass executions of suspected enemies of the Revolution."),
            .init(term: "Thermidor", definition: "The July 1794 coup that ended Robespierre and the Terror."),
        ],
        mindMap: .init(center: "French Revolution", branches: [
            .init(label: "Causes", children: ["Debt", "Unfair taxes", "Bread prices", "Enlightenment"]),
            .init(label: "1789", children: ["Estates-General", "Tennis Court Oath", "Bastille", "Rights of Man"]),
            .init(label: "Radical phase", children: ["War with Austria", "King executed", "The Terror"]),
            .init(label: "End of the Terror", children: ["Thermidor", "Robespierre executed"]),
        ]),
        flagged: [],
        flashcards: [
            .init(front: "Why did Louis XVI call the Estates-General?", back: "To raise taxes and deal with the crown's debt."),
            .init(front: "Tennis Court Oath", back: "June 1789: the National Assembly swore not to disband until France had a constitution."),
            .init(front: "Date of the storming of the Bastille", back: "14 July 1789."),
            .init(front: "When was Louis XVI executed?", back: "January 1793."),
            .init(front: "Who led the Committee of Public Safety?", back: "Maximilien Robespierre."),
            .init(front: "What ended the Terror?", back: "The Thermidor coup of July 1794, when Robespierre was overthrown and executed."),
            .init(front: "Third Estate", back: "Everyone who was not clergy or nobility, and who paid most of the taxes."),
        ],
        quiz: [
            .init(question: "What turned the Third Estate into the National Assembly?",
                  options: ["The king's order", "Their own declaration in June 1789", "The storming of the Bastille", "A vote by the nobles"],
                  answerIndex: 1, explanation: "The Third Estate declared itself the National Assembly in June 1789."),
            .init(question: "Which came last?",
                  options: ["Tennis Court Oath", "Storming of the Bastille", "Execution of Louis XVI", "Rights of Man"],
                  answerIndex: 2, explanation: "Louis XVI was executed in January 1793, after the events of 1789."),
            .init(question: "Who carried most of France's tax burden before 1789?",
                  options: ["The clergy", "The nobility", "The Third Estate", "The king"],
                  answerIndex: 2, explanation: "The First and Second Estates were largely exempt."),
        ],
        sample: true
    )
}
