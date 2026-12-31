// Only the prose is scored. Titles, timing cues and pronunciation help are UI.
public enum Reading {
    public static let title = "The Sea in the Balcony"
    public static let pauses = [5, 10, 15, 30, 60]
    public static let glossary = "Rialto, Anjali, Cannes, Farooq, Kozhikode, Beena"
    public static let sections = [
        """
        The first day I worked at the Rialto, Anjali gave me a torch, a pencil and a square of blue carpet.

        “The torch is for late arrivals,” she said. “The pencil is for the ice cream orders. What do you suppose the carpet is for?”

        I had spent a week preparing for this interview. I could name all the films that had won prizes at Cannes since the year I was born. I knew how to change a fuse. I knew which bus to catch if the last show finished after midnight.

        “To kneel on?”

        “Exactly. Get down here and help me look for a tooth.”

        We found it under a seat in the third row, next to a silver button and a small green marble. Anjali put the tooth in an envelope marked Tuesday and gave me the marble.

        “Welcome to the pictures,” she said.
        """,
        """
        Every Thursday afternoon the Rialto showed a film without sound. The practice had begun during a dispute with a man who owned the loudspeakers, and by the time the dispute was settled, the audience had developed a taste for it.

        There was a piano in the corner. A retired dentist named Farooq played whatever he thought the actors might like to hear.

        For a chase he played very slowly. For a wedding he played as fast as his fingers would go.

        “Have you ever been in a wedding?” he asked me once. “Do you remember having a moment to sit down?”

        I liked Thursdays. You could hear the rain on the roof and the little click of the projector and sometimes a hundred people all taking a breath together.

        Then one Thursday in August, Farooq sent word from Kozhikode that he had missed his train.

        He had left us a list of instructions on a postcard. The first was to water the fern in the lobby. The second was to keep the piano shut if it looked as though it might rain.
        """,
        """
        By half past two a queue had formed outside. By three it stretched past the bakery and around the corner into Market Road.

        Anjali stood on a chair and made an announcement.

        “Ladies and gentlemen, today we are going to need a little help.”

        She explained the situation. A woman in a yellow sari said she could play the first half of a waltz. A boy offered to whistle. Somebody at the back had a drum, although it turned out he meant a drum of cooking oil.

        “Good,” said Anjali. “Bring it in.”

        She sent me to the shop across the street for two wooden spoons. When I got back, she was drawing a map of the auditorium on the back of an old poster.

        “Where do you want the sea?” she asked.

        I looked at the map.

        “How big is it?”

        “The whole ocean.”

        “Balcony,” I said. “Definitely the balcony.”
        """,
        """
        Our film that afternoon was about a lighthouse keeper called Beena who had never learned to swim. In the opening scene she sat at a table peeling an apple in one long strip.

        The audience watched in perfect silence.

        On the screen a dog came in through the kitchen door. Somewhere near the front a very small child said, quite distinctly, “Woof.”

        Beena looked up.

        The child looked up.

        The dog put its chin on the table and the entire front row began to pant.

        I was standing in the aisle with my torch. Beside me, Anjali was laughing so hard she had to take off her glasses.

        Then the picture changed. A fishing boat was making its way out of the harbour, and it was time for the sea.

        I lifted my torch and drew a slow circle on the ceiling.

        Up in the balcony, forty people began to slide their feet across the floor.
        """,
        """
        At first it sounded like furniture being moved in the flat upstairs. Then somebody found a rhythm. The sound swelled, broke against the brass rail and fell away. It came back a little louder. Louder still.

        The boy who had offered to whistle gave us a gull. The woman in the yellow sari played her half of the waltz, twice, and the boat slipped out of sight.

        For the next hour I hardly saw the picture. I was too busy watching the people who were watching it.

        A thin man with a splendid moustache took charge of the wind. Two sisters made the sound of horses by tapping their heels against the seats. When the storm arrived, the owner of the cooking oil stood up, rolled his sleeves to the elbow and gave us such a magnificent clap of thunder that I dropped my pencil.

        I was on my knees looking for it when the lights came on.
        """,
        """
        Standing in the doorway was Farooq, carrying a suitcase and a paper parcel tied with string.

        “Am I late?” he whispered.

        I told him we had reached the part where Beena has to cross the channel in a little red boat.

        “Ah,” he said. “The difficult bit.”

        He put down his suitcase. I thought he would make his way to the piano, but instead he took a seat beside the child in the front row.

        On the screen Beena bent over the oars. The boat turned in a slow circle. She tried again. Again the boat turned.

        Farooq opened his parcel. Inside were two new shoes wrapped in brown paper. He took the paper in both hands and crumpled it gently, once, twice, once, twice.

        I knew that sound. I had heard it every morning of my childhood, lying in bed above the landing where the fishermen tied up their boats. It was the creak of wood against wood.

        Beena pulled. The little boat went straight.

        At the end of the show nobody moved until the last of the credits had gone by. Then the child beside Farooq climbed onto her seat and turned to face the balcony.

        “Please,” she said, “can we have the sea again?”
        """
    ]
    public static let reference = sections.joined(separator:"\n\n")
    public static let openings = sections.dropFirst().map { section in
        section.split(whereSeparator: { $0.isWhitespace }).prefix(5).joined(separator:" ")
    }
    // A mismatch is a listening prompt. It could be an ordinary spelling error.
    public static func matches(in text:String) -> [Bool] {
        let tokens=words(text)
        return openings.map { opening in
            let start=words(opening)
            return tokens.indices.contains { tokens[$0...].starts(with:start) }
        }
    }
}
